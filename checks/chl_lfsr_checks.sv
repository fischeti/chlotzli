// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_lfsr`, bound into every instance: a load never sets the state to zero,
// which the LFSR could never leave.

`include "chlotzli/assertions.svh"

module chl_lfsr_checks #(
  parameter int unsigned Width
) (
  input logic             clk_i,
  input logic             rst_ni,
  input logic             load_i,
  input logic [Width-1:0] d_i
);
  `CHL_ASSERT(load_nonzero, load_i |-> (d_i != '0), "load_i with d_i zero locks the LFSR up")
endmodule

bind chl_lfsr chl_lfsr_checks #(
  .Width(Width)
) i_checks (
  .clk_i (clk_i),
  .rst_ni(rst_ni),
  .load_i(load_i),
  .d_i   (d_i)
);
