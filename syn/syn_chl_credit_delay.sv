// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_credit_delay`, for `just synth`.

module syn_chl_credit_delay (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        valid_i,
  input  logic [15:0] data_i,
  output logic        credit_o,
  output logic        valid_o,
  output logic [15:0] data_o,
  input  logic        credit_i
);
  chl_credit_delay #(
    .data_t   (logic [15:0]),
    .FwdStages(3),
    .RetStages(2)
  ) i_delay (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (valid_i),
    .data_i  (data_i),
    .credit_o(credit_o),
    .valid_o (valid_o),
    .data_o  (data_o),
    .credit_i(credit_i)
  );
endmodule
