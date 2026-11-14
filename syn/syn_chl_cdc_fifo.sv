// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_cdc_fifo`, for `just synth`.

module syn_chl_cdc_fifo (
  input  logic        src_clk_i,
  input  logic        src_rst_ni,
  input  logic        src_valid_i,
  output logic        src_ready_o,
  input  logic [15:0] src_data_i,
  output logic [3:0]  src_count_o,
  input  logic        dst_clk_i,
  input  logic        dst_rst_ni,
  output logic        dst_valid_o,
  input  logic        dst_ready_i,
  output logic [15:0] dst_data_o,
  output logic [3:0]  dst_count_o
);
  chl_cdc_fifo #(
    .data_t    (logic [15:0]),
    .Depth     (8),
    .SyncStages(2)
  ) i_fifo (
    .src_clk_i  (src_clk_i),
    .src_rst_ni (src_rst_ni),
    .src_valid_i(src_valid_i),
    .src_ready_o(src_ready_o),
    .src_data_i (src_data_i),
    .src_count_o(src_count_o),
    .dst_clk_i  (dst_clk_i),
    .dst_rst_ni (dst_rst_ni),
    .dst_valid_o(dst_valid_o),
    .dst_ready_i(dst_ready_i),
    .dst_data_o (dst_data_o),
    .dst_count_o(dst_count_o)
  );
endmodule
