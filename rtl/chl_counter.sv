// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Up/down counter of `Width` bits that wraps around. In a cycle with `en_i`, the count moves by
// `step_i`, up or down as `down_i` says; tie `step_i` to 1 for a plain counter. `load_i` sets the
// count to `d_i` instead, and `clear_i` back to `ResetValue`, as a reset would; `clear_i` wins over
// `load_i`, and either over `en_i`. The count resets to `ResetValue`.
//
// `overflow_o` is high in a cycle where the count wraps: it moves up past the top, or down below
// zero. It depends combinationally on the inputs and the count, and is low in a cycle where
// `clear_i` or `load_i` replaces the count.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_counter #(
  parameter int unsigned      Width,
  /// Count after reset and after `clear_i`.
  parameter logic [Width-1:0] ResetValue = '0
) (
  input  logic             clk_i,
  input  logic             rst_ni,
  /// Set the count to `ResetValue`.
  input  logic             clear_i,
  /// Set the count to `d_i`.
  input  logic             load_i,
  input  logic [Width-1:0] d_i,
  /// Move the count by `step_i`.
  input  logic             en_i,
  /// Count down rather than up.
  input  logic             down_i,
  input  logic [Width-1:0] step_i,
  /// The count.
  output logic [Width-1:0] q_o,
  /// The count wraps in this cycle.
  output logic             overflow_o
);
  typedef logic [Width-1:0] count_t;

  `CHL_STATIC_ASSERT(width, Width >= 1, "Width must be at least 1")

  count_t count_q, count_d;
  logic   count_load;

  // One bit wider than the count: the top bit is the carry out when counting up and the borrow
  // when counting down, so it is set exactly when the count wraps.
  logic [Width:0] moved;

  assign moved = down_i ? ({1'b0, count_q} - {1'b0, step_i}) : ({1'b0, count_q} + {1'b0, step_i});

  always_comb begin
    count_d = moved[Width-1:0];
    if (load_i) count_d = d_i;
    if (clear_i) count_d = ResetValue;
  end

  assign count_load = clear_i || load_i || en_i;
  assign q_o        = count_q;
  assign overflow_o = en_i && !load_i && !clear_i && moved[Width];

  `CHL_FFL(count_q, count_d, count_load, ResetValue)
endmodule
