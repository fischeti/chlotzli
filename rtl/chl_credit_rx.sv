// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Receiving side of a credit-based link from a `chl_credit_tx` with the same `NumCredits`. Items
// from the link, which has no `ready`, go into a `chl_fifo` of `NumCredits` slots and out as a
// valid/ready stream; every item taken out frees a slot and sends a `credit_o` pulse back. The
// sender holds a credit for every free slot that it does not know about yet, so the link never
// brings an item without room for it.
//
// See `chl_credit_tx` for pipelining the link and the credit return. The output is the FIFO's:
// an item comes out the cycle after it came in, and nothing combinational reaches the output from
// the link. `credit_o` is the output handshake, `valid_o && ready_i`.

module chl_credit_rx #(
  parameter type         data_t,
  parameter int unsigned NumCredits
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  /// Link: an item in every cycle with `valid_i`.
  input  logic  valid_i,
  input  data_t data_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o,
  /// A slot was freed.
  output logic  credit_o
);
  // Room for an item from the link; low only if the sender broke the credit count, which the
  // checks catch. Only they read it, so it is unread without them.
  (* astli_allow = "unused-signal" *) logic link_ready;

  chl_fifo #(
    .data_t(data_t),
    .Depth (NumCredits)
  ) i_buffer (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .flush_i(1'b0),
    .valid_i(valid_i),
    .ready_o(link_ready),
    .data_i (data_i),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .data_o (data_o),
    .count_o()
  );

  assign credit_o = valid_o && ready_i;
endmodule
