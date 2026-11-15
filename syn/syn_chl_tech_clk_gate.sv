// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_tech_clk_gate`, for `just synth`.

module syn_chl_tech_clk_gate (
  input  logic clk_i,
  input  logic en_i,
  input  logic test_en_i,
  output logic clk_o
);
  chl_tech_clk_gate i_clk_gate (
    .clk_i    (clk_i),
    .en_i     (en_i),
    .test_en_i(test_en_i),
    .clk_o    (clk_o)
  );
endmodule
