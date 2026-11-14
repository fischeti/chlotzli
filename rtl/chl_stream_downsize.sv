// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Splits every item of a valid/ready stream into `Ratio` items, `data_i[0]`, in the low bits, first
// and `data_i[Ratio-1]` last. `data_i` is a packed array, so `data_t` must be a packed type, and a
// vector `Ratio` times as wide connects to it directly.
//
// The output runs at full throughput: one part goes out per cycle, and the input item is taken
// together with its last part. `Ratio = 1` passes the stream through unchanged.
//
// Nothing is stored but a `chl_counter` of the parts sent: the input item stays offered until its
// last part goes out, and `data_o` comes from a `Ratio`:1 mux on the count. So it relies on the
// input holding its item until taken, as valid/ready requires. `valid_o` depends on `valid_i`,
// `data_o` on `data_i`, and `ready_o` on `ready_i`; nothing reaches `valid_o` from `ready_i`. Put a
// `chl_cut` on either side to break these paths.

`include "chlotzli/assertions.svh"

module chl_stream_downsize #(
  parameter type         data_t,
  parameter int unsigned Ratio
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// Input handshake.
  input  logic valid_i,
  output logic ready_o,
  input  data_t [Ratio-1:0] data_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o
);
  localparam int unsigned CountWidth = chl_pkg::idx_width(Ratio);

  typedef logic [CountWidth-1:0] count_t;

  `CHL_STATIC_ASSERT(ratio, Ratio >= 1, "Ratio must be at least 1")

  // Parts of the input item sent so far, from 0 to `Ratio - 1`.
  count_t count;
  logic   last, pop, wrap;

  assign last    = (count == count_t'(Ratio - 1));
  assign valid_o = valid_i;
  assign data_o  = data_i[count];
  assign ready_o = ready_i && last;
  assign pop     = valid_o && ready_i;
  assign wrap    = pop && last;

  chl_counter #(
    .Width(CountWidth)
  ) i_count (
    .clk_i     (clk_i),
    .rst_ni    (rst_ni),
    .clear_i   (wrap),
    .load_i    (1'b0),
    .d_i       ('0),
    .en_i      (pop),
    .down_i    (1'b0),
    .step_i    (count_t'(1)),
    .q_o       (count),
    .overflow_o()
  );
endmodule
