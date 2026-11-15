// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Sending side of a credit-based link to a `chl_credit_rx` with the same `NumCredits`. It takes
// valid/ready items and sends each on the link, which has no `ready`: `valid_o` is one item. It
// starts with `NumCredits` credits, one per slot in the receiver's buffer, uses one for every item
// and takes one back with every `credit_i` pulse. It takes items only while it holds a credit, so
// the receiver always has room, however long the link and the credit return take.
//
// Pipeline the link and the credit return with plain registers, such as `chl_delay`: neither needs
// any handshake. They only lengthen the round trip, `chl_pkg::credit_round_trip`; with at least
// that many credits, the link carries an item in every cycle, with fewer it carries one per
// credit and round trip. Both sides must reset together, so that no credit is lost or doubled.
//
// `ready_o` depends only on the credit count, so a credit that comes back is used from the next
// cycle on. `valid_o` and `data_o` depend combinationally on `valid_i` and `data_i`.

`include "chlotzli/assertions.svh"

module chl_credit_tx #(
  parameter type         data_t,
  parameter int unsigned NumCredits
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  /// Input handshake.
  input  logic  valid_i,
  output logic  ready_o,
  input  data_t data_i,
  /// Link: an item in every cycle with `valid_o`.
  output logic  valid_o,
  output data_t data_o,
  /// The receiver freed a slot.
  input  logic  credit_i
);
  localparam int unsigned CountWidth = chl_pkg::count_width(NumCredits);

  typedef logic [CountWidth-1:0] count_t;

  `CHL_STATIC_ASSERT(num_credits, NumCredits >= 1, "NumCredits must be at least 1")

  // Credits held. An item sent and a credit back in the same cycle leave the count as it is.
  count_t credits;
  logic   send, change;

  assign ready_o = (credits != '0);
  assign send    = valid_i && ready_o;
  assign valid_o = send;
  assign data_o  = data_i;
  assign change  = send ^ credit_i;

  chl_counter #(
    .Width     (CountWidth),
    .ResetValue(count_t'(NumCredits))
  ) i_credits (
    .clk_i     (clk_i),
    .rst_ni    (rst_ni),
    .clear_i   (1'b0),
    .load_i    (1'b0),
    .d_i       ('0),
    .en_i      (change),
    .down_i    (send),
    .step_i    (count_t'(1)),
    .q_o       (credits),
    .overflow_o()
  );
endmodule
