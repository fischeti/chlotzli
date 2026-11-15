// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_tech_clk_mux2`, for `just synth`.

module syn_chl_tech_clk_mux2 (
  input  logic clk0_i,
  input  logic clk1_i,
  input  logic sel_i,
  output logic clk_o
);
  chl_tech_clk_mux2 i_clk_mux2 (
    .clk0_i(clk0_i),
    .clk1_i(clk1_i),
    .sel_i (sel_i),
    .clk_o (clk_o)
  );
endmodule
