// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_credit_counter`, for `just synth`.

module syn_chl_credit_counter (
  input  logic       clk_i,
  input  logic       rst_ni,
  input  logic [3:0] take_i,
  input  logic [3:0] give_i,
  output logic [3:0] credits_o,
  output logic       empty_o,
  output logic       full_o
);
  chl_credit_counter #(
    .NumCredits(12)
  ) i_credits (
    .clk_i    (clk_i),
    .rst_ni   (rst_ni),
    .take_i   (take_i),
    .give_i   (give_i),
    .credits_o(credits_o),
    .empty_o  (empty_o),
    .full_o   (full_o)
  );
endmodule
