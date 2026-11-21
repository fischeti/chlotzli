// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Brings one bit into the `clk_i` domain through a chain of `Stages` flops, so a value that
// changes at any time, from another clock or none, is resolved before `q_o` shows it. A change of
// `d_i` reaches `q_o` at the `Stages`-th edge of `clk_i` that samples it, or one later if the first
// flop happens to resolve to the old value. The number of stages sets how much time a
// flop that goes metastable gets to settle; pick it for the technology and clock rate, which is why
// it has no default.
//
// One bit only: the bits of a bus would settle on different edges and could show a value that
// never existed. Cross a bus as Gray code, where only one bit changes at a time, or with a
// handshake.
//
// `rst_ni` resets every stage to `ResetValue` at once and may be released at any time: every
// stage then holds `ResetValue`, so only the first can see a change near an edge, and the chain
// resolves it like any other. The reset is asynchronous even with `CHL_SYNC_RESET`, as it must take
// effect without a clock: `chl_rst_sync` relies on both.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_sync #(
  parameter int unsigned Stages,
  parameter logic        ResetValue = 1'b0
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// Bit from another domain.
  input  logic d_i,
  /// The bit in this domain.
  output logic q_o
);
  `CHL_STATIC_ASSERT(stages, Stages >= 2, "Stages must be at least 2")

  // `async_reg` keeps the chain together and tells tools that know it to treat it as a
  // synchronizer.
  (* async_reg = "true" *) logic [Stages-1:0] sync_q;
  logic [Stages-1:0] sync_d;

  assign sync_d = {sync_q[Stages-2:0], d_i};
  assign q_o    = sync_q[Stages-1];

  `CHL_FF_ARST(sync_q, sync_d, {Stages{ResetValue}})
endmodule
