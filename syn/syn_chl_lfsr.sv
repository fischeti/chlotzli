// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_lfsr`, for `just synth`.

module syn_chl_lfsr (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        en_i,
  input  logic        load_i,
  input  logic [15:0] d_i,
  output logic [15:0] q_o
);
  chl_lfsr #(
    .Width     (16),
    .ResetValue(16'h5a5a)
  ) i_lfsr (
    .clk_i (clk_i),
    .rst_ni(rst_ni),
    .en_i  (en_i),
    .load_i(load_i),
    .d_i   (d_i),
    .q_o   (q_o)
  );
endmodule
