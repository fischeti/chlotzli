// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Proof harness for `chl_credit_tx`, for `just formal`: one sender whose link and receiver are left
// free, so the proof holds for any link and credit return, however long and however irregular. The
// harness counts the items in flight, sent but not yet answered by a credit, and assumes only what
// any receiver does: a credit comes back for an item sent in an earlier cycle, never for more items
// than are in flight. The input keeps to the valid/ready rule.
//
// In every cycle out of reset, no more than `NumCredits` items are in flight, so a receiver with
// `NumCredits` slots never overflows. `ready_o` must be high exactly when fewer are, so no credit
// is wasted, and the link must carry each item taken, unchanged, in the cycle it is taken. The
// covers show the credits running out with an item waiting, a send and a credit in one cycle, and
// every credit back after they ran out.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module fv_chl_credit_tx #(
  parameter int unsigned NumCredits = 3,
  parameter int unsigned DataWidth  = 4
) (
  input logic clk_i,
  input logic rst_ni,
  input logic valid_i,
  input logic [DataWidth-1:0] data_i,
  input logic credit_i
);
  // One bit more than the count, so that a sender that overdraws shows as too many in flight
  // instead of wrapping around.
  localparam int unsigned FlightWidth = chl_pkg::count_width(NumCredits) + 1;

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [FlightWidth-1:0] flight_t;

  logic  ready, link_valid;
  data_t link_data;

  chl_credit_tx #(
    .data_t    (data_t),
    .NumCredits(NumCredits)
  ) i_tx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (valid_i),
    .ready_o (ready),
    .data_i  (data_i),
    .valid_o (link_valid),
    .data_o  (link_data),
    .credit_i(credit_i)
  );

  // Every trace starts in reset; `start_q` marks its first cycle. A proof takes the initial value
  // as the state the trace starts in, which only this register needs.
  (* astli_allow = "variable-initializer" *) logic start_q = 1'b1;
  always_ff @(posedge clk_i) start_q <= 1'b0;
  `CHL_ASSUME(reset_first, !start_q || !rst_ni, "the trace does not start in reset", clk_i, 1'b1)
  `CHL_ASSUME_STREAM(in, valid_i, ready, data_i)

  // Items sent on the link and not yet answered by a credit.
  flight_t flight_q, flight_d;
  logic    take, ran_out_q, ran_out_d;

  assign take     = valid_i && ready;
  assign flight_d = flight_q + flight_t'(link_valid) - flight_t'(credit_i);

  `CHL_FF(flight_q, flight_d, '0)

  `CHL_ASSUME(credit_for_item, !credit_i || (flight_q != '0),
              "a credit came back for no item in flight")

  `CHL_ASSERT(in_flight, int'(flight_q) <= int'(NumCredits),
              "more than NumCredits items in flight; the receiver overflows")
  `CHL_ASSERT(ready, ready == (int'(flight_q) < int'(NumCredits)),
              "ready_o is not high exactly when a credit is held")
  `CHL_ASSERT(link_valid, link_valid == take, "the link does not carry exactly the items taken")
  `CHL_ASSERT(link_data, !link_valid || (link_data == data_i), "the link changed an item")

  // `ran_out_q`: the credits ran out at some point since reset.
  assign ran_out_d = ran_out_q || !ready;

  `CHL_FF(ran_out_q, ran_out_d, 1'b0)

  `CHL_COVER(out_of_credits, valid_i && !ready)
  `CHL_COVER(send_and_credit, link_valid && credit_i)
  `CHL_COVER(all_back, ran_out_q && (flight_q == '0))
endmodule
