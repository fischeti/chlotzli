// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_credit_rx`, bound into every instance: the link never brings an item
// while the buffer is full. That would lose the item; it means the sender started with more
// credits than this side's `NumCredits`, or a credit was doubled.

`include "chlotzli/assertions.svh"

module chl_credit_rx_checks (
  input logic clk_i,
  input logic rst_ni,
  input logic valid_i,
  /// The buffer has room.
  input logic link_ready_i
);
  `CHL_ASSERT(no_overflow, !valid_i || link_ready_i,
              "the link brought an item while the buffer was full; it is lost")
endmodule

bind chl_credit_rx chl_credit_rx_checks i_checks (
  .clk_i       (clk_i),
  .rst_ni      (rst_ni),
  .valid_i     (valid_i),
  .link_ready_i(link_ready)
);
