// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_tech_sram_1rw`, bound into every instance, the behaviour or a
// technology's replacement: every access is at an address below `NumWords`. The SRAM has no reset,
// so the checks run in every cycle.

`include "chlotzli/assertions.svh"

module chl_tech_sram_1rw_checks #(
  parameter int unsigned NumWords
) (
  input logic clk_i,
  input logic req_i,
  input logic [chl_pkg::idx_width(NumWords)-1:0] addr_i
);
  `CHL_ASSERT(addr_in_range, !req_i || (int'(addr_i) < int'(NumWords)),
              "access at an address of NumWords or more", clk_i, 1'b1)
endmodule

bind chl_tech_sram_1rw chl_tech_sram_1rw_checks #(
  .NumWords(NumWords)
) i_checks (
  .clk_i (clk_i),
  .req_i (req_i),
  .addr_i(addr_i)
);
