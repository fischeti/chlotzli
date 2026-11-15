// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Keeps count of `NumCredits` credits: it starts with all of them, `take_i` uses some in a cycle
// and `give_i` brings some back. Either may be any number, so it fits a sender that uses several
// credits for one item, or one that shares its credits among several sources; `chl_credit_tx` uses
// it for one credit per item.
//
// `credits_o` is the count, `empty_o` says none is left and `full_o` that all are back, so nothing
// is in flight. All three depend on the count only. A cycle may take credits that come back in the
// same cycle: the count must stay from 0 to `NumCredits` after `give_i` and `take_i`, which the
// checks make sure of.
//
// One `chl_counter` steps by the difference between `give_i` and `take_i`.

`include "chlotzli/assertions.svh"

module chl_credit_counter #(
  parameter int unsigned NumCredits
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// Credits used in this cycle.
  input  logic [chl_pkg::count_width(NumCredits)-1:0] take_i,
  /// Credits back in this cycle.
  input  logic [chl_pkg::count_width(NumCredits)-1:0] give_i,
  /// Credits held.
  output logic [chl_pkg::count_width(NumCredits)-1:0] credits_o,
  /// No credit is held.
  output logic empty_o,
  /// Every credit is held.
  output logic full_o
);
  localparam int unsigned CountWidth = chl_pkg::count_width(NumCredits);

  typedef logic [CountWidth-1:0] count_t;

  `CHL_STATIC_ASSERT(num_credits, NumCredits >= 1, "NumCredits must be at least 1")

  logic   change, down;
  count_t step;

  assign change = (take_i != give_i);
  assign down   = (take_i > give_i);
  assign step   = down ? (take_i - give_i) : (give_i - take_i);

  chl_counter #(
    .Width     (CountWidth),
    .ResetValue(count_t'(NumCredits))
  ) i_count (
    .clk_i     (clk_i),
    .rst_ni    (rst_ni),
    .clear_i   (1'b0),
    .load_i    (1'b0),
    .d_i       ('0),
    .en_i      (change),
    .down_i    (down),
    .step_i    (step),
    .q_o       (credits_o),
    .overflow_o()
  );

  assign empty_o = (credits_o == '0);
  assign full_o  = (credits_o == count_t'(NumCredits));
endmodule
