// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Linear-feedback shift register of `Width` bits, for pseudo-random numbers, scrambling and test
// patterns; not for anything that must be unpredictable. In a cycle with `en_i`, the state takes
// one step; `load_i` sets it to `d_i` instead. It resets to `ResetValue`.
//
// The state never becomes zero, the one state it could not leave. With the default `Taps` from
// `chl_pkg::lfsr_taps`, for `Width` from 2 to 64, it runs through all `2^Width - 1` other states
// before it repeats. Other `Taps` give that length only if their polynomial is primitive.
//
// Galois form: a step shifts the state down by one bit and, if the bit shifted out was set, XORs
// `Taps` into it. Each bit takes at most one XOR, so a step is fast at any `Width`. Any one bit of
// the state, read at every step, is a pseudo-random bit stream with the same period; consecutive
// states are strongly correlated, as each is mostly the last one shifted.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_lfsr #(
  parameter int unsigned      Width,
  /// Feedback: bit `k - 1` set for each term `x^k` of the polynomial `x^Width + ... + 1`.
  parameter logic [Width-1:0] Taps       = Width'(chl_pkg::lfsr_taps(Width)),
  /// State after reset; must not be zero.
  parameter logic [Width-1:0] ResetValue = Width'(1)
) (
  input  logic             clk_i,
  input  logic             rst_ni,
  /// Take one step.
  input  logic             en_i,
  /// Set the state to `d_i`, which must not be zero.
  input  logic             load_i,
  input  logic [Width-1:0] d_i,
  /// The state.
  output logic [Width-1:0] q_o
);
  typedef logic [Width-1:0] state_t;

  `CHL_STATIC_ASSERT(width, Width >= 2, "Width must be at least 2")
  `CHL_STATIC_ASSERT(taps, Taps[Width-1],
                     "Taps must have bit Width-1 set; chl_pkg::lfsr_taps knows Width 2 to 64 only")
  `CHL_STATIC_ASSERT(reset_value, ResetValue != '0, "ResetValue must not be zero")

  state_t state_q, state_d, stepped;
  logic   state_load;

  assign stepped = (state_q >> 1) ^ (state_q[0] ? Taps : '0);

  always_comb begin
    state_d = stepped;
    if (load_i) state_d = d_i;
  end

  assign state_load = en_i || load_i;
  assign q_o        = state_q;

  `CHL_FFL(state_q, state_d, state_load, ResetValue)
endmodule
