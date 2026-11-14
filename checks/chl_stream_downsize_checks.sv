// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_stream_downsize`, bound into every instance: the input keeps
// `valid_i` and its item until `ready_o` takes it. The cell stores none of the item, so one that
// changed after some parts went out would come out mixed.

`include "chlotzli/assertions.svh"

module chl_stream_downsize_checks #(
  parameter type         data_t,
  parameter int unsigned Ratio
) (
  input logic clk_i,
  input logic rst_ni,
  input logic valid_i,
  /// The cell's `ready_o`.
  input logic ready_i,
  input data_t [Ratio-1:0] data_i
);
  `CHL_ASSERT_STREAM(in, valid_i, ready_i, data_i)
endmodule

bind chl_stream_downsize chl_stream_downsize_checks #(
  .data_t(data_t),
  .Ratio (Ratio)
) i_checks (
  .clk_i  (clk_i),
  .rst_ni (rst_ni),
  .valid_i(valid_i),
  .ready_i(ready_o),
  .data_i (data_i)
);
