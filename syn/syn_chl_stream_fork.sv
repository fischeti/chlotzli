// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_fork`, for `just synth`.

module syn_chl_stream_fork (
  input  logic       clk_i,
  input  logic       rst_ni,
  input  logic       valid_i,
  output logic       ready_o,
  output logic [2:0] valid_o,
  input  logic [2:0] ready_i
);
  chl_stream_fork #(
    .NumOut(3)
  ) i_fork (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(valid_i),
    .ready_o(ready_o),
    .valid_o(valid_o),
    .ready_i(ready_i)
  );
endmodule
