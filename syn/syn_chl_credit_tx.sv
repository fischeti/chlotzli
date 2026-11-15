// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_credit_tx`, for `just synth`.

module syn_chl_credit_tx (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        valid_i,
  output logic        ready_o,
  input  logic [15:0] data_i,
  output logic        valid_o,
  output logic [15:0] data_o,
  input  logic        credit_i
);
  chl_credit_tx #(
    .data_t    (logic [15:0]),
    .NumCredits(5)
  ) i_tx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (valid_i),
    .ready_o (ready_o),
    .data_i  (data_i),
    .valid_o (valid_o),
    .data_o  (data_o),
    .credit_i(credit_i)
  );
endmodule
