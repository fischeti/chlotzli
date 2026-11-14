// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_mux`, for `just synth`.

module syn_chl_stream_mux (
  input  logic [4:0]       valid_i,
  output logic [4:0]       ready_o,
  input  logic [4:0][15:0] data_i,
  input  logic [2:0]       sel_i,
  output logic             valid_o,
  input  logic             ready_i,
  output logic [15:0]      data_o
);
  logic [15:0] data[5];

  for (genvar i = 0; i < 5; i++) begin : gen_data
    assign data[i] = data_i[i];
  end

  chl_stream_mux #(
    .data_t(logic [15:0]),
    .NumIn (5)
  ) i_mux (
    .valid_i(valid_i),
    .ready_o(ready_o),
    .data_i (data),
    .sel_i  (sel_i),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .data_o (data_o)
  );
endmodule
