// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_xbar` with a random source per input and a random sink per output. Each item
// carries its input and sequence number and goes to a random output. Every cycle, per output:
// `valid_o` is high exactly when some input offers it an item; the input `idx_o` names offers one,
// to this output, and `data_o` is that item; a stalled output holds. Per input, `ready_o` is high
// exactly when an output takes its item. Every item must come out once, in order per input. An
// input that has sent its `NumItems` items then offers a `sel_i` that names no output, if there is
// one, which no output may take. Passes once every item came out,
// and fails if that takes more than `MaxCycles` cycles.

(* astli_test *)
module tb_chl_stream_xbar;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// One input and one output.
    OneToOne,
    /// One input to several outputs, through muxes.
    OneToMany,
    /// Several inputs to one output, fixed priority.
    ManyToOne,
    /// More outputs than inputs.
    MoreOuts,
    /// More outputs than inputs, fixed priority through muxes.
    MoreOutsFixedMux,
    /// As many inputs as outputs, through muxes.
    Square,
    /// More inputs than outputs.
    MoreIns,
    /// Eight each way, fixed priority.
    Large
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = OneToOne;
  /// Items per input.
  parameter int unsigned NumItems  = 300;
  parameter int unsigned MaxCycles = 100_000;

  typedef struct packed {
    int unsigned          num_in;
    int unsigned          num_out;
    chl_pkg::arb_policy_e policy;
    chl_pkg::stream_arb_impl_e impl;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, 1, chl_pkg::ArbRoundRobin, chl_pkg::StreamArbTree}, // OneToOne
      '{1, 4, chl_pkg::ArbRoundRobin, chl_pkg::StreamArbMux},  // OneToMany
      '{3, 1, chl_pkg::ArbFixed, chl_pkg::StreamArbTree},      // ManyToOne
      '{2, 3, chl_pkg::ArbRoundRobin, chl_pkg::StreamArbTree}, // MoreOuts
      '{3, 5, chl_pkg::ArbFixed, chl_pkg::StreamArbMux},       // MoreOutsFixedMux
      '{4, 4, chl_pkg::ArbRoundRobin, chl_pkg::StreamArbMux},  // Square
      '{5, 3, chl_pkg::ArbRoundRobin, chl_pkg::StreamArbTree}, // MoreIns
      '{8, 8, chl_pkg::ArbFixed, chl_pkg::StreamArbTree}       // Large
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned          NumIn  = Cfg.num_in;
  localparam int unsigned          NumOut = Cfg.num_out;
  localparam chl_pkg::arb_policy_e Policy = Cfg.policy;
  localparam chl_pkg::stream_arb_impl_e Impl = Cfg.impl;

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
  localparam int unsigned InIdxWidth  = chl_pkg::idx_width(NumIn);
  localparam int unsigned OutIdxWidth = chl_pkg::idx_width(NumOut);
  localparam int unsigned NumSels     = 2 ** OutIdxWidth;

  typedef logic [InIdxWidth-1:0] in_idx_t;
  typedef logic [OutIdxWidth-1:0] out_idx_t;
  typedef struct packed {
    logic [7:0]  src;
    logic [15:0] seq;
  } item_t;

  logic [NumIn-1:0]     in_valid, in_ready;
  item_t [NumIn-1:0]    in_data;
  out_idx_t [NumIn-1:0] in_sel;
  logic [NumOut-1:0]    out_valid, out_ready;
  item_t [NumOut-1:0]   out_data;
  in_idx_t [NumOut-1:0] out_idx;

  chl_stream_xbar #(
    .data_t(item_t),
    .NumIn (NumIn),
    .NumOut(NumOut),
    .Policy(Policy),
    .Impl  (Impl)
  ) i_dut (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .valid_i(in_valid),
    .ready_o(in_ready),
    .data_i (in_data),
    .sel_i  (in_sel),
    .valid_o(out_valid),
    .ready_i(out_ready),
    .data_o (out_data),
    .idx_o  (out_idx)
  );

  // Sources: offer the next item of each input to a random output, with random gaps; hold it until
  // accepted. After the last item, offer a `sel_i` that names no output, if the width has one.
  for (genvar i = 0; i < NumIn; i++) begin : gen_source
    int unsigned sent;
    logic        valid, accepted;
    item_t       data;
    out_idx_t    sel;

    assign in_valid[i] = valid;
    assign in_data[i]  = data;
    assign in_sel[i]   = sel;

    initial begin
      sent  = 0;
      valid = 1'b0;
      data  = '0;
      sel   = '0;
      @(posedge rst_n);
      while (sent < NumItems) begin
        @(posedge clk);
        accepted = valid && in_ready[i];
        if (accepted) sent++;
        @(negedge clk);
        if (!valid || accepted) begin
          valid = (sent < NumItems) && ($urandom_range(3) != 0);
          data  = '{src: 8'(i), seq: 16'(sent)};
          sel   = out_idx_t'($urandom_range(NumOut - 1));
        end
      end
      if (NumSels > NumOut) begin
        valid = 1'b1;
        sel   = out_idx_t'($urandom_range(NumSels - 1, NumOut));
      end
    end
  end

  // Sinks: random back-pressure, each on its own.
  initial begin
    out_ready = '0;
    forever begin
      @(negedge clk);
      for (int unsigned o = 0; o < NumOut; o++) out_ready[o] = ($urandom_range(3) != 0);
    end
  end

  // Items taken per input, and each output as it was in the last cycle.
  int unsigned        received[NumIn];
  int unsigned        total;
  logic [NumOut-1:0]  stalled;
  item_t [NumOut-1:0] stalled_data;
  logic [NumOut-1:0]  expected_valid;
  logic [NumIn-1:0]   expected_ready;
  in_idx_t            src;

  initial begin
    for (int unsigned i = 0; i < NumIn; i++) received[i] = 0;
    total   = 0;
    stalled = '0;
    done    = 1'b0;
    @(posedge rst_n);
    while (total < NumIn * NumItems) begin
      @(posedge clk);
      expected_valid = '0;
      for (int unsigned i = 0; i < NumIn; i++) begin
        if (in_valid[i] && (int'(in_sel[i]) < NumOut)) expected_valid[in_sel[i]] = 1'b1;
      end
      if (out_valid != expected_valid) begin
        $fatal(1, "%0dx%0d/%0d/%0d: valid_o %b, expected %b", NumIn, NumOut, Policy, Impl,
               out_valid, expected_valid);
      end
      expected_ready = '0;
      for (int unsigned o = 0; o < NumOut; o++) begin
        src = out_idx[o];
        if (out_valid[o]) begin
          if (!in_valid[src] || (int'(in_sel[src]) != o)) begin
            $fatal(1, "%0dx%0d/%0d/%0d: output %0d chose input %0d, which offers it nothing", NumIn,
                   NumOut, Policy, Impl, o, src);
          end
          if (out_data[o] != in_data[src]) begin
            $fatal(1, "%0dx%0d/%0d/%0d: output %0d data_o is not the item of input %0d", NumIn,
                   NumOut, Policy, Impl, o, src);
          end
        end
        if (stalled[o] && (!out_valid[o] || (out_data[o] != stalled_data[o]))) begin
          $fatal(1, "%0dx%0d/%0d/%0d: output %0d changed while stalled", NumIn, NumOut, Policy,
                 Impl, o);
        end
        if (out_valid[o] && out_ready[o]) begin
          if ((out_data[o].src != 8'(src)) || (out_data[o].seq != 16'(received[src]))) begin
            $fatal(1, "%0dx%0d/%0d/%0d: input %0d item %0d: output %0d got item %0d of input %0d",
                   NumIn, NumOut, Policy, Impl, src, received[src], o, out_data[o].seq,
                   out_data[o].src);
          end
          expected_ready[src] = 1'b1;
          received[src]++;
          total++;
        end
        stalled[o]      = out_valid[o] && !out_ready[o];
        stalled_data[o] = out_data[o];
      end
      if (in_ready != expected_ready) begin
        $fatal(1, "%0dx%0d/%0d/%0d: ready_o %b, expected %b", NumIn, NumOut, Policy, Impl, in_ready,
               expected_ready);
      end
    end
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end

  initial begin
    repeat (MaxCycles) @(posedge clk);
    $fatal(1, "still running after %0d cycles", MaxCycles);
  end
endmodule
