// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Forks one valid/ready stream into `NumOut`: every output takes every item exactly once, each in
// its own time, and the input moves on once all have taken it. Only the handshakes go through
// here; send `data_i` to every output directly, as it holds while the item is offered.
//
// Each output that took the current item is marked, and is not offered the item again. Every
// `valid_o` depends only on `valid_i` and those marks, never on a `ready_i`; `ready_o` depends on
// every `ready_i`. So an output that is ready at once never waits for a slow one, and the input is
// taken in the cycle the last output takes it; with every output ready, one item passes per cycle.
//
// If `valid_i` drops before every output took the item, which valid/ready does not allow, the
// marks are cleared, so the next item still goes to every output.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_stream_fork #(
  parameter int unsigned NumOut
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// Input handshake.
  input  logic valid_i,
  output logic ready_o,
  /// Output handshakes.
  output logic [NumOut-1:0] valid_o,
  input  logic [NumOut-1:0] ready_i
);
  `CHL_STATIC_ASSERT(num_out, NumOut >= 1, "NumOut must be at least 1")

  // Outputs that already took the current item.
  logic [NumOut-1:0] taken_q, taken_d;
  logic accept;

  assign valid_o = {NumOut{valid_i}} & ~taken_q;
  // Every output took the item before or takes it now.
  assign ready_o = &(taken_q | ready_i);
  assign accept  = valid_i && ready_o;
  // A new item starts unmarked; one that is withdrawn too.
  assign taken_d = (accept || !valid_i) ? '0 : (taken_q | (valid_o & ready_i));

  `CHL_FF(taken_q, taken_d, '0)
endmodule
