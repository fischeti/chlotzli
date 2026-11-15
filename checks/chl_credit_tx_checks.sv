// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_credit_tx`, bound into every instance: the input keeps `valid_i` and
// its item until `ready_o` takes it. The `chl_credit_counter` inside checks the credits.

`include "chlotzli/assertions.svh"

module chl_credit_tx_checks #(
  parameter type data_t
) (
  input logic  clk_i,
  input logic  rst_ni,
  input logic  valid_i,
  /// The cell's `ready_o`.
  input logic  ready_i,
  input data_t data_i
);
  `CHL_ASSERT_STREAM(in, valid_i, ready_i, data_i)
endmodule

bind chl_credit_tx chl_credit_tx_checks #(
  .data_t(data_t)
) i_checks (
  .clk_i  (clk_i),
  .rst_ni (rst_ni),
  .valid_i(valid_i),
  .ready_i(ready_o),
  .data_i (data_i)
);
