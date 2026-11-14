// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_upsize`, for `just synth`.

module syn_chl_stream_upsize (
  input  logic            clk_i,
  input  logic            rst_ni,
  input  logic            valid_i,
  output logic            ready_o,
  input  logic [7:0]      data_i,
  output logic            valid_o,
  input  logic            ready_i,
  output logic [2:0][7:0] data_o
);
  logic [7:0] data[3];

  for (genvar k = 0; k < 3; k++) begin : gen_data
    assign data_o[k] = data[k];
  end

  chl_stream_upsize #(
    .data_t(logic [7:0]),
    .Ratio (3)
  ) i_upsize (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(valid_i),
    .ready_o(ready_o),
    .data_i (data_i),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .data_o (data)
  );
endmodule
