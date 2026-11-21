// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Proof harness for a whole credit link, for `just formal`: a `chl_credit_tx` and a
// `chl_credit_rx` with `NumCredits`, joined by a `chl_credit_delay` with `FwdStages` on the link
// and `RetStages` on the credit return, as `tb_chl_credit` joins them. The source and the sink are
// free; the source keeps to the valid/ready rule.
//
// The model is a queue of the items in the link, taken at the input and not yet out. In every cycle
// out of reset, the receiver has room whenever the link brings an item, no more than `NumCredits`
// items are in the link, and the output offers only the model's oldest item: so none is lost,
// duplicated, reordered or changed, however source and sink stall. While the sink has taken every
// item it was offered, the input also stalls for at most `RoundTrip - NumCredits` cycles in a row,
// so never with at least `chl_pkg::credit_round_trip` credits, and the link never stops. The
// covers show the receiver full, and with fewer credits, a stall of exactly that length.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module fv_chl_credit_link #(
  parameter int unsigned FwdStages  = 2,
  parameter int unsigned RetStages  = 3,
  parameter int unsigned NumCredits = chl_pkg::credit_round_trip(FwdStages, RetStages),
  parameter int unsigned DataWidth  = 4
) (
  input logic clk_i,
  input logic rst_ni,
  input logic valid_i,
  input logic [DataWidth-1:0] data_i,
  input logic ready_i
);
  localparam int unsigned RoundTrip  = chl_pkg::credit_round_trip(FwdStages, RetStages);
  // One bit more than the count, so that too many items show as such instead of wrapping around.
  localparam int unsigned CountWidth = chl_pkg::count_width(NumCredits) + 1;
  // The longest the input may stall in a row while the sink takes every item: the credits cover
  // `NumCredits` cycles of each round trip.
  localparam int unsigned MaxStall   = (NumCredits >= RoundTrip) ? 0 : RoundTrip - NumCredits;
  localparam int unsigned StallWidth = chl_pkg::count_width(RoundTrip) + 1;

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [CountWidth-1:0] count_t;
  typedef logic [StallWidth-1:0] stall_t;

  logic  ready, tx_valid, rx_valid, rx_credit, tx_credit, valid;
  data_t tx_data, rx_data, data;

  chl_credit_tx #(
    .data_t    (data_t),
    .NumCredits(NumCredits)
  ) i_tx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (valid_i),
    .ready_o (ready),
    .data_i  (data_i),
    .valid_o (tx_valid),
    .data_o  (tx_data),
    .credit_i(tx_credit)
  );

  chl_credit_delay #(
    .data_t   (data_t),
    .FwdStages(FwdStages),
    .RetStages(RetStages)
  ) i_link (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (tx_valid),
    .data_i  (tx_data),
    .credit_o(tx_credit),
    .valid_o (rx_valid),
    .data_o  (rx_data),
    .credit_i(rx_credit)
  );

  chl_credit_rx #(
    .data_t    (data_t),
    .NumCredits(NumCredits)
  ) i_rx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (rx_valid),
    .data_i  (rx_data),
    .valid_o (valid),
    .ready_i (ready_i),
    .data_o  (data),
    .credit_o(rx_credit)
  );

  // Every trace starts in reset; `start_q` marks its first cycle. A proof takes the initial value
  // as the state the trace starts in, which only this register needs.
  (* astli_allow = "variable-initializer" *) logic start_q = 1'b1;
  always_ff @(posedge clk_i) start_q <= 1'b0;
  `CHL_ASSUME(reset_first, !start_q || !rst_ni, "the trace does not start in reset", clk_i, 1'b1)
  `CHL_ASSUME_STREAM(in, valid_i, ready, data_i)

  // The model: the items in the link, oldest first, and how many of them sit in the receiver.
  data_t [NumCredits-1:0] model_q, model_d, shifted;
  count_t model_count_q, model_count_d, rx_count_q, rx_count_d;
  logic   push, pop, refused_q, refused_d;

  assign push = valid_i && ready;
  assign pop  = valid && ready_i;

  always_comb begin
    shifted = model_q;
    if (pop) shifted = model_q >> DataWidth;
    model_d = shifted;
    if (push && (int'(model_count_q - count_t'(pop)) < int'(NumCredits))) begin
      model_d[model_count_q-count_t'(pop)] = data_i;
    end
    model_count_d = model_count_q + count_t'(push) - count_t'(pop);
  end

  assign rx_count_d = rx_count_q + count_t'(rx_valid) - count_t'(pop);
  // `refused_q`: since reset, the sink has left an offered item waiting at least once.
  assign refused_d  = refused_q || (valid && !ready_i);

  `CHL_FF(model_q, model_d, '0)
  `CHL_FF(model_count_q, model_count_d, '0)
  `CHL_FF(rx_count_q, rx_count_d, '0)
  `CHL_FF(refused_q, refused_d, 1'b0)

  `CHL_ASSERT(rx_room, !rx_valid || (int'(rx_count_q) < int'(NumCredits)),
              "the link brought an item while the receiver was full")
  `CHL_ASSERT(in_link, int'(model_count_q) <= int'(NumCredits),
              "more than NumCredits items in the link")
  `CHL_ASSERT(output, !valid || ((model_count_q != '0) && (data == model_q[0])),
              "the output is not the oldest item in the link")

  // `stall`: the cycles in a row, this one included, in which the input was not ready.
  stall_t stall, stall_q;

  assign stall = ready ? '0 : stall_q + stall_t'(1);

  `CHL_FF(stall_q, stall, '0)

  `CHL_ASSERT(stall, refused_q || (int'(stall) <= int'(MaxStall)),
              "the input stalled longer than its credits allow, although the sink took every item")

  if (MaxStall != 0) begin : gen_short
    `CHL_COVER(longest_stall, !refused_q && (int'(stall) == int'(MaxStall)))
  end

  `CHL_COVER(rx_full, int'(rx_count_q) == int'(NumCredits))
endmodule
