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
  logic [15:0] in_data[4];
  logic [1:0]  in_sel[4];
  logic [15:0] out_data[3];
  logic [1:0]  out_idx[3];

  for (genvar i = 0; i < 4; i++) begin : gen_in
    assign in_data[i] = data_i[i];
    assign in_sel[i]  = sel_i[i];
  end

  for (genvar o = 0; o < 3; o++) begin : gen_out
    assign data_o[o] = out_data[o];
    assign idx_o[o]  = out_idx[o];
  end

  chl_stream_xbar #(
    .data_t(logic [15:0]),
    .NumIn (4),
    .NumOut(3)
  ) i_xbar (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(valid_i),
    .ready_o(ready_o),
    .data_i (in_data),
    .sel_i  (in_sel),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .data_o (out_data),
    .idx_o  (out_idx)
  );
endmodule
