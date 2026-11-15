// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_credit_tx`, bound into every instance: the input keeps `valid_i` and
// its item until `ready_o` takes it, and no credit comes back that was not used, which would mean
// the receiver has fewer slots than `NumCredits` or a credit was doubled.

`include "chlotzli/assertions.svh"

module chl_credit_tx_checks #(
  parameter type         data_t,
  parameter int unsigned NumCredits
) (
  input logic  clk_i,
  input logic  rst_ni,
  input logic  valid_i,
  /// The cell's `ready_o`.
  input logic  ready_i,
  input data_t data_i,
  input logic  credit_i,
  /// The cell's credit count, and whether it sends an item in this cycle.
  input logic [chl_pkg::count_width(NumCredits)-1:0] credits_i,
  input logic send_i
);
  `CHL_ASSERT_STREAM(in, valid_i, ready_i, data_i)
  `CHL_ASSERT(credit_used, (credit_i && !send_i) |-> (int'(credits_i) < NumCredits),
              "credit_i returned a credit that was never used")
endmodule

bind chl_credit_tx chl_credit_tx_checks #(
  .data_t    (data_t),
  .NumCredits(NumCredits)
) i_checks (
  .clk_i    (clk_i),
  .rst_ni   (rst_ni),
  .valid_i  (valid_i),
  .ready_i  (ready_o),
  .data_i   (data_i),
  .credit_i (credit_i),
  .credits_i(credits),
  .send_i   (send)
);
