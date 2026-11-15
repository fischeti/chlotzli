// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Sending side of a credit-based link to a `chl_credit_rx` with the same `NumCredits`. It takes
// valid/ready items and sends each on the link, which has no `ready`: `valid_o` is one item. It
// starts with `NumCredits` credits, one per slot in the receiver's buffer, uses one for every item
// and takes one back with every `credit_i` pulse. It takes items only while it holds a credit, so
// the receiver always has room, however long the link and the credit return take.
//
// Pipeline the link and the credit return with plain registers, such as `chl_credit_delay`:
// neither needs any handshake. They only lengthen the round trip, `chl_pkg::credit_round_trip`; with at least
// that many credits, the link carries an item in every cycle, with fewer it carries one per
// credit and round trip. Both sides must reset together, so that no credit is lost or doubled.
//
// The count is a `chl_credit_counter`. `ready_o` depends only on it, so a credit that comes back
// is used from the next cycle on. `valid_o` and `data_o` depend combinationally on `valid_i` and
// `data_i`.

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

  logic   send, empty;
  count_t take, give;

  assign ready_o = !empty;
  assign send    = valid_i && ready_o;
  assign valid_o = send;
  assign data_o  = data_i;
  assign take    = count_t'(send);
  assign give    = count_t'(credit_i);

  chl_credit_counter #(
    .NumCredits(NumCredits)
  ) i_credits (
    .clk_i    (clk_i),
    .rst_ni   (rst_ni),
    .take_i   (take),
    .give_i   (give),
    .credits_o(),
    .empty_o  (empty),
    .full_o   ()
  );
endmodule
