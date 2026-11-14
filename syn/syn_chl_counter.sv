// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_counter`, for `just synth`.

module syn_chl_counter (
  input  logic       clk_i,
  input  logic       rst_ni,
  input  logic       clear_i,
  input  logic       load_i,
  input  logic [7:0] d_i,
  input  logic       en_i,
  input  logic       down_i,
  input  logic [7:0] step_i,
  output logic [7:0] q_o,
  output logic       overflow_o
);
  chl_counter #(
    .Width     (8),
    .ResetValue(8'h80)
  ) i_counter (
    .clk_i     (clk_i),
    .rst_ni    (rst_ni),
    .clear_i   (clear_i),
    .load_i    (load_i),
    .d_i       (d_i),
    .en_i      (en_i),
    .down_i    (down_i),
    .step_i    (step_i),
    .q_o       (q_o),
    .overflow_o(overflow_o)
  );
endmodule
