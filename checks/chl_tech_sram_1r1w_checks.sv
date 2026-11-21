// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_tech_sram_1r1w`, bound into every instance, the behaviour or a
// technology's replacement: every access is at an address below `NumWords`, and no read is of the
// address written in the same cycle. The SRAM has no reset, so the checks run in every cycle.

`include "chlotzli/assertions.svh"

module chl_tech_sram_1r1w_checks #(
  parameter int unsigned NumWords
) (
  input logic clk_i,
  input logic rd_req_i,
  input logic [chl_pkg::idx_width(NumWords)-1:0] rd_addr_i,
  input logic wr_req_i,
  input logic [chl_pkg::idx_width(NumWords)-1:0] wr_addr_i
);
  `CHL_ASSERT(rd_addr_in_range, !rd_req_i || (int'(rd_addr_i) < int'(NumWords)),
              "read at an address of NumWords or more", clk_i, 1'b1)
  `CHL_ASSERT(wr_addr_in_range, !wr_req_i || (int'(wr_addr_i) < int'(NumWords)),
              "write at an address of NumWords or more", clk_i, 1'b1)
  `CHL_ASSERT(no_read_of_write, !(rd_req_i && wr_req_i) || (rd_addr_i != wr_addr_i),
              "read and write of the same address in one cycle", clk_i, 1'b1)
endmodule

bind chl_tech_sram_1r1w chl_tech_sram_1r1w_checks #(
  .NumWords(NumWords)
) i_checks (
  .clk_i    (clk_i),
  .rd_req_i (rd_req_i),
  .rd_addr_i(rd_addr_i),
  .wr_req_i (wr_req_i),
  .wr_addr_i(wr_addr_i)
);
