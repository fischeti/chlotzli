// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Gathers every `Ratio` items of a valid/ready stream into one: `data_o[0]`, in the low bits, is
// the first of them, `data_o[Ratio-1]` the last. `data_o` is a packed array, so `data_t` must be a
// packed type, and a vector `Ratio` times as wide connects to it directly.
//
// The first `Ratio - 1` items are taken as they come and held in registers; the last passes
// straight through, so the output item goes out in the cycle its last part comes in, and the input
// runs at full throughput. `Ratio = 1` passes the stream through unchanged.
//
// There is no way to send out a partial item: every output item is made of `Ratio` input items.
//
// Each part is written once into its own register and never moved; a `chl_counter` tracks how many
// are held. While the last part is offered, `valid_o` depends on `valid_i`, `ready_o` on
// `ready_i`, and `data_o` on `data_i`; nothing reaches `valid_o` from `ready_i`. Put a `chl_cut` on
// either side to break these paths.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_stream_upsize #(
  parameter type         data_t,
  parameter int unsigned Ratio
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  /// Input handshake.
  input  logic  valid_i,
  output logic  ready_o,
  input  data_t data_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t [Ratio-1:0] data_o
);
  localparam int unsigned CountWidth = chl_pkg::idx_width(Ratio);

  typedef logic [CountWidth-1:0] count_t;

  `CHL_STATIC_ASSERT(ratio, Ratio >= 1, "Ratio must be at least 1")

  // Parts held, from 0 to `Ratio - 1`; the input item is the last part while all are held.
  count_t count;
  logic   last, push, wrap;

  assign last    = (count == count_t'(Ratio - 1));
  assign valid_o = valid_i && last;
  assign ready_o = !last || ready_i;
  assign push    = valid_i && ready_o;
  assign wrap    = push && last;

  chl_counter #(
    .Width(CountWidth)
  ) i_count (
    .clk_i     (clk_i),
    .rst_ni    (rst_ni),
    .clear_i   (wrap),
    .load_i    (1'b0),
    .d_i       ('0),
    .en_i      (push),
    .down_i    (1'b0),
    .step_i    (count_t'(1)),
    .q_o       (count),
    .overflow_o()
  );

  for (genvar k = 0; k < Ratio - 1; k++) begin : gen_part
    data_t part_q;
    logic  part_load;

    assign part_load = push && (count == count_t'(k));
    assign data_o[k] = part_q;

    `CHL_FFLNR(part_q, data_i, part_load)
  end

  assign data_o[Ratio-1] = data_i;
endmodule
