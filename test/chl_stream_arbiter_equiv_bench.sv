// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Both implementations of `chl_stream_arbiter` side by side on the same inputs, which toggle
// freely, held items or not, so stalled grants also get dropped. Every cycle both must agree on
// `valid_o` and `ready_o`, and on `idx_o` and `data_o` while `valid_o` is high. Raises `done_o`
// after `NumCycles` cycles.

module chl_stream_arbiter_equiv_bench #(
  parameter int unsigned          NumIn,
  parameter chl_pkg::arb_policy_e Policy,
  parameter int unsigned          NumCycles = 5000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumIn);

  typedef logic [IdxWidth-1:0] idx_t;
  typedef logic [15:0] data_t;

  logic [NumIn-1:0] in_valid, mux_ready, tree_ready;
  data_t            in_data[NumIn];
  logic             out_ready, mux_valid, tree_valid;
  data_t            mux_data, tree_data;
  idx_t             mux_idx, tree_idx;

  chl_stream_arbiter #(
    .data_t(data_t),
    .NumIn (NumIn),
    .Policy(Policy),
    .Impl  (chl_pkg::StreamArbMux)
  ) i_mux (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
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
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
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
      @(negedge clk_i);
      for (int unsigned i = 0; i < NumIn; i++) begin
        in_valid[i] = ($urandom_range(3) != 0);
        in_data[i]  = data_t'($urandom());
      end
      out_ready = ($urandom_range(2) != 0);
    end
  end

  initial begin
    done_o = 1'b0;
    @(posedge rst_ni);
    repeat (NumCycles) begin
      @(posedge clk_i);
      if ((mux_valid != tree_valid) || (mux_ready != tree_ready)) begin
        $fatal(1, "%0d/%0d: valid_o %0b/%0b, ready_o %b/%b for valid_i %b", NumIn, Policy,
               mux_valid, tree_valid, mux_ready, tree_ready, in_valid);
      end
      if (mux_valid && ((mux_idx != tree_idx) || (mux_data != tree_data))) begin
        $fatal(1, "%0d/%0d: idx_o %0d/%0d, data_o %0h/%0h for valid_i %b", NumIn, Policy, mux_idx,
               tree_idx, mux_data, tree_data, in_valid);
      end
    end
    done_o = 1'b1;
  end
endmodule
