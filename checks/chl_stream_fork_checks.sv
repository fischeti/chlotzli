// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_stream_fork`, bound into every instance: the input keeps `valid_i`
// until `ready_o` takes the item. The fork recovers from a withdrawn item, but an output that took
// it already has seen an item that never went everywhere.

`include "chlotzli/assertions.svh"

module chl_stream_fork_checks (
  input logic clk_i,
  input logic rst_ni,
  input logic valid_i,
  /// The cell's `ready_o`.
  input logic ready_i
);
  `CHL_ASSERT_STREAM(in, valid_i, ready_i, 1'b0)
endmodule

bind chl_stream_fork chl_stream_fork_checks i_checks (
  .clk_i  (clk_i),
  .rst_ni (rst_ni),
  .valid_i(valid_i),
  .ready_i(ready_o)
);
