// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Both implementations of `chl_stream_arbiter` side by side on the same inputs, which toggle
// freely, held items or not, so stalled grants also get dropped. Every cycle both must agree on
// `valid_o` and `ready_o`, and on `idx_o` and `data_o` while `valid_o` is high. Passes after
// `NumCycles` cycles. The inputs break the valid/ready rule on purpose, so the cells' own checks of
// that rule are switched off for the whole run.

(* astli_test *)
module tb_chl_stream_arbiter_equiv;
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
  parameter int unsigned NumCycles = 5000;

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

  // The inputs break the valid/ready rule on purpose: switch the cells' checks off.
  initial $assertoff;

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
  typedef logic [15:0] data_t;

  logic [NumIn-1:0]  in_valid, mux_ready, tree_ready;
  data_t [NumIn-1:0] in_data;
  logic  out_ready, mux_valid, tree_valid;
  data_t mux_data, tree_data;
  idx_t  mux_idx, tree_idx;

  chl_stream_arbiter #(
    .data_t(data_t),
    .NumIn (NumIn),
    .Policy(Policy),
    .Impl  (chl_pkg::StreamArbMux)
  ) i_mux (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .valid_i(in_valid),
    .ready_o(mux_ready),
    .data_i (in_data),
    .valid_o(mux_valid),
    .ready_i(out_ready),
    .data_o (mux_data),
    .idx_o  (mux_idx)
  );

  chl_stream_arbiter #(
    .data_t(data_t),
    .NumIn (NumIn),
    .Policy(Policy),
    .Impl  (chl_pkg::StreamArbTree)
  ) i_tree (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .valid_i(in_valid),
    .ready_o(tree_ready),
    .data_i (in_data),
    .valid_o(tree_valid),
    .ready_i(out_ready),
    .data_o (tree_data),
    .idx_o  (tree_idx)
  );

  // Inputs and sink, driven at the falling edge: inputs offer often, so stalls and contention
  // are common.
  initial begin
    in_valid  = '0;
    out_ready = 1'b0;
    for (int unsigned i = 0; i < NumIn; i++) in_data[i] = '0;
    forever begin
      @(negedge clk);
      for (int unsigned i = 0; i < NumIn; i++) begin
        in_valid[i] = ($urandom_range(3) != 0);
        in_data[i]  = data_t'($urandom());
      end
      out_ready = ($urandom_range(2) != 0);
    end
  end

  initial begin
    done = 1'b0;
    @(posedge rst_n);
    repeat (NumCycles) begin
      @(posedge clk);
      if ((mux_valid != tree_valid) || (mux_ready != tree_ready)) begin
        $fatal(1, "%0d/%0d: valid_o %0b/%0b, ready_o %b/%b for valid_i %b", NumIn, Policy,
               mux_valid, tree_valid, mux_ready, tree_ready, in_valid);
      end
      if (mux_valid && ((mux_idx != tree_idx) || (mux_data != tree_data))) begin
        $fatal(1, "%0d/%0d: idx_o %0d/%0d, data_o %0h/%0h for valid_i %b", NumIn, Policy, mux_idx,
               tree_idx, mux_data, tree_data, in_valid);
      end
    end
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
