// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_xbar`, for `just synth`.

module syn_chl_stream_xbar (
  input  logic             clk_i,
  input  logic             rst_ni,
  input  logic [3:0]       valid_i,
  output logic [3:0]       ready_o,
  input  logic [3:0][15:0] data_i,
  input  logic [3:0][1:0]  sel_i,
  output logic [2:0]       valid_o,
  input  logic [2:0]       ready_i,
  output logic [2:0][15:0] data_o,
  output logic [2:0][1:0]  idx_o
);
  chl_stream_xbar #(
    .data_t(logic [15:0]),
    .NumIn (4),
    .NumOut(3)
  ) i_xbar (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(valid_i),
    .ready_o(ready_o),
    .data_i (data_i),
    .sel_i  (sel_i),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .data_o (data_o),
    .idx_o  (idx_o)
  );
endmodule
