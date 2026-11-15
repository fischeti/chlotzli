// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_arbiter` with a random source per input and a random sink. Each item carries its
// input and sequence number. Every cycle: only the chosen input sees `ready_o`, and only when the
// output is taken; the chosen input offers an item and `data_o` is that item; a stalled output
// holds. Every item must come out once, from the input `idx_o` names, in order per input. Passes
// once every input sent `NumItems` items and all came out. `tb_chl_stream_arbiter_equiv` runs both
// implementations side by side.

(* astli_test *)
module tb_chl_stream_arbiter;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A single input.
    Single,
    /// The smallest number of inputs that is no power of two.
    RrNonPow2Min,
    /// Another that is no power of two.
    RrNonPow2,
    /// A power of two.
    RrPow2,
    /// Fixed priority, a power of two.
    FixedPow2,
    /// Fixed priority, no power of two.
    FixedNonPow2
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Single;
  (* astli_sweep *)
  parameter chl_pkg::stream_arb_impl_e Impl = chl_pkg::StreamArbTree;
  /// Items per input.
  parameter int unsigned NumItems = 500;

  typedef struct packed {
    int unsigned          num_in;
    chl_pkg::arb_policy_e policy;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, chl_pkg::ArbRoundRobin}, // Single
      '{3, chl_pkg::ArbRoundRobin}, // RrNonPow2Min
      '{5, chl_pkg::ArbRoundRobin}, // RrNonPow2
      '{8, chl_pkg::ArbRoundRobin}, // RrPow2
      '{4, chl_pkg::ArbFixed},      // FixedPow2
      '{6, chl_pkg::ArbFixed}       // FixedNonPow2
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned          NumIn  = Cfg.num_in;
  localparam chl_pkg::arb_policy_e Policy = Cfg.policy;

  logic clk, rst_n, done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumIn);

  typedef logic [IdxWidth-1:0] idx_t;
  typedef struct packed {
    logic [7:0]  src;
    logic [15:0] seq;
  } item_t;

  logic [NumIn-1:0]  in_valid, in_ready;
  item_t [NumIn-1:0] in_data;
  logic  out_valid, out_ready;
  item_t out_data;
  idx_t  idx;

  chl_stream_arbiter #(
    .data_t(item_t),
    .NumIn (NumIn),
    .Policy(Policy),
    .Impl  (Impl)
  ) i_dut (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .valid_i(in_valid),
    .ready_o(in_ready),
    .data_i (in_data),
    .valid_o(out_valid),
    .ready_i(out_ready),
    .data_o (out_data),
    .idx_o  (idx)
  );

  // Sources: offer the next item of each input, with random gaps; hold it until accepted.
  for (genvar i = 0; i < NumIn; i++) begin : gen_source
    int unsigned sent;
    logic        valid, accepted;
    item_t       data;

    assign in_valid[i] = valid;
    assign in_data[i]  = data;

    initial begin
      sent  = 0;
      valid = 1'b0;
      data  = '0;
      @(posedge rst_n);
      while (sent < NumItems) begin
        @(posedge clk);
        accepted = valid && in_ready[i];
        if (accepted) sent++;
        @(negedge clk);
        if (!valid || accepted) begin
          valid = (sent < NumItems) && ($urandom_range(3) != 0);
          data  = '{src: 8'(i), seq: 16'(sent)};
        end
      end
    end
  end

  // Sink: random back-pressure.
  initial begin
    out_ready = 1'b0;
    forever begin
      @(negedge clk);
      out_ready = ($urandom_range(3) != 0);
    end
  end

  // Items received per input, and the output as it was in the last cycle.
  int unsigned      received[NumIn];
  int unsigned      total;
  logic             stalled;
  item_t            stalled_data;
  logic [NumIn-1:0] expected_ready;

  initial begin
    for (int unsigned i = 0; i < NumIn; i++) received[i] = 0;
    total   = 0;
    stalled = 1'b0;
    done    = 1'b0;
    @(posedge rst_n);
    while (total < NumIn * NumItems) begin
      @(posedge clk);
      if (out_valid != (in_valid != '0)) begin
        $fatal(1, "%0d/%0d/%0d: valid_o %0b for valid_i %b", NumIn, Policy, Impl, out_valid,
               in_valid);
      end
      expected_ready = (out_valid && out_ready) ? (NumIn'(1) << idx) : '0;
      if (in_ready != expected_ready) begin
        $fatal(1, "%0d/%0d/%0d: ready_o %b, idx_o %0d", NumIn, Policy, Impl, in_ready, idx);
      end
      if (out_valid && !in_valid[idx]) begin
        $fatal(1, "%0d/%0d/%0d: chose input %0d, which offers nothing", NumIn, Policy, Impl, idx);
      end
      if (out_valid && (out_data != in_data[idx])) begin
        $fatal(1, "%0d/%0d/%0d: data_o is not the item of input %0d", NumIn, Policy, Impl, idx);
      end
      if (stalled && (!out_valid || (out_data != stalled_data))) begin
        $fatal(1, "%0d/%0d/%0d: output changed while stalled", NumIn, Policy, Impl);
      end
      if (out_valid && out_ready) begin
        if ((out_data.src != 8'(idx)) || (out_data.seq != 16'(received[idx]))) begin
          $fatal(1, "%0d/%0d/%0d: input %0d item %0d: got item %0d of input %0d", NumIn, Policy,
                 Impl, idx, received[idx], out_data.seq, out_data.src);
        end
        received[idx]++;
        total++;
      end
      stalled      = out_valid && !out_ready;
      stalled_data = out_data;
    end
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
