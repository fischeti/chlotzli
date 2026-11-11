// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Sends each item of one valid/ready stream to the output that `sel_i` names. `sel_i` belongs to
// the item: like the data, it must hold while the item is offered. Only the handshakes go through
// here; send `data_i` to every output directly, as only the chosen one sees `valid_o`.
//
// A `sel_i` of `NumOut` or more names no output: no output is offered the item and `ready_o` stays
// low, so the item waits rather than being dropped.
//
// Purely combinational. Each `valid_o` depends on `valid_i` and `sel_i`; `ready_o` depends on
// `sel_i` and every `ready_i`. Nothing reaches a `valid_o` from a `ready_i`.

`include "chlotzli/assertions.svh"

module chl_stream_demux #(
  parameter int unsigned NumOut
) (
  /// Input handshake.
  input  logic valid_i,
  output logic ready_o,
  /// Output the item goes to.
  input  logic [chl_pkg::idx_width(NumOut)-1:0] sel_i,
  /// Output handshakes.
  output logic [NumOut-1:0] valid_o,
  input  logic [NumOut-1:0] ready_i
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumOut);

  `CHL_STATIC_ASSERT(num_out, NumOut >= 1, "NumOut must be at least 1")

  // The chosen output, one-hot; zero if `sel_i` names none.
  logic [NumOut-1:0] chosen;

  for (genvar i = 0; i < NumOut; i++) begin : gen_out
    assign chosen[i] = (sel_i == IdxWidth'(i));
  end

  assign valid_o = {NumOut{valid_i}} & chosen;
  assign ready_o = |(chosen & ready_i);
endmodule
