// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_arbiter` (mux), for `just synth`.

module syn_chl_stream_arbiter_mux (
  input  logic             clk_i,
  input  logic             rst_ni,
  input  logic [3:0]       valid_i,
  output logic [3:0]       ready_o,
  input  logic [3:0][15:0] data_i,
  output logic             valid_o,
  input  logic             ready_i,
  output logic [15:0]      data_o,
  output logic [1:0]       idx_o
);
  logic [15:0] data[4];

  for (genvar i = 0; i < 4; i++) begin : gen_data
    assign data[i] = data_i[i];
  end

  chl_stream_arbiter #(
    .data_t(logic [15:0]),
    .NumIn (4),
    .Policy(chl_pkg::ArbFixed),
    .Impl  (chl_pkg::StreamArbMux)
  ) i_arbiter (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(valid_i),
    .ready_o(ready_o),
    .data_i (data),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .data_o (data_o),
    .idx_o  (idx_o)
  );
endmodule
