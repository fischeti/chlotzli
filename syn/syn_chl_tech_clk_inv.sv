// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_tech_clk_inv`, for `just synth`.

module syn_chl_tech_clk_inv (
  input  logic clk_i,
  output logic clk_o
);
  chl_tech_clk_inv i_clk_inv (
    .clk_i(clk_i),
    .clk_o(clk_o)
  );
endmodule
