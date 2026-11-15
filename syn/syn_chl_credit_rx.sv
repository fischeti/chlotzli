// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_credit_rx`, for `just synth`.

module syn_chl_credit_rx (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        valid_i,
  input  logic [15:0] data_i,
  output logic        valid_o,
  input  logic        ready_i,
  output logic [15:0] data_o,
  output logic        credit_o
);
  chl_credit_rx #(
    .data_t    (logic [15:0]),
    .NumCredits(5)
  ) i_rx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (valid_i),
    .data_i  (data_i),
    .valid_o (valid_o),
    .ready_i (ready_i),
    .data_o  (data_o),
    .credit_o(credit_o)
  );
endmodule
