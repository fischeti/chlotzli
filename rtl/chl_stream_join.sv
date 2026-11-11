// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Joins `NumIn` valid/ready streams into one: an item goes out once every input offers one, and
// all inputs are taken together, in the cycle the output is. Only the handshakes go through here;
// combine the inputs' data for the output directly, as it holds while the items are offered.
//
// Purely combinational. `valid_o` depends on every `valid_i`; each `ready_o` depends on `ready_i`
// and on every `valid_i`, which valid/ready allows. Nothing reaches `valid_o` from `ready_i`.

`include "chlotzli/assertions.svh"

module chl_stream_join #(
  parameter int unsigned NumIn
) (
  /// Input handshakes.
  input  logic [NumIn-1:0] valid_i,
  output logic [NumIn-1:0] ready_o,
  /// Output handshake.
  output logic             valid_o,
  input  logic             ready_i
);
  `CHL_STATIC_ASSERT(num_in, NumIn >= 1, "NumIn must be at least 1")

  assign valid_o = &valid_i;
  assign ready_o = {NumIn{valid_o && ready_i}};
endmodule
