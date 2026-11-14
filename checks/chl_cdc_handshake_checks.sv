// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_cdc_handshake`, bound into every instance: the source keeps
// `src_valid_i` and its item until `src_ready_o` takes it.

`include "chlotzli/assertions.svh"

module chl_cdc_handshake_checks #(
  parameter type data_t
) (
  input logic  src_clk_i,
  input logic  src_rst_ni,
  input logic  src_valid_i,
  /// The cell's `src_ready_o`.
  input logic  src_ready_i,
  input data_t src_data_i
);
  `CHL_ASSERT_STREAM(src, src_valid_i, src_ready_i, src_data_i, src_clk_i, src_rst_ni)
endmodule

bind chl_cdc_handshake chl_cdc_handshake_checks #(
  .data_t(data_t)
) i_checks (
  .src_clk_i  (src_clk_i),
  .src_rst_ni (src_rst_ni),
  .src_valid_i(src_valid_i),
  .src_ready_i(src_ready_o),
  .src_data_i (src_data_i)
);
