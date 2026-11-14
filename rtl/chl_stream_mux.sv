// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Passes on the valid/ready stream of the input that `sel_i` names, with its data; the other
// inputs wait. The counterpart of `chl_stream_demux`, and of `chl_stream_arbiter` for a choice
// made outside. `sel_i` belongs to the output item: like the item, it must hold while `valid_o` is
// high until `ready_i` takes it. While the output is not offered, it may change freely.
//
// A `sel_i` of `NumIn` or more names no input: `valid_o` and every `ready_o` stay low, so every
// input waits.
//
// Purely combinational. `valid_o` depends on `sel_i` and every `valid_i`, `data_o` on `sel_i` and
// every `data_i`; each `ready_o` depends on `sel_i` and `ready_i`. Nothing reaches `valid_o` from
// `ready_i`.

`include "chlotzli/assertions.svh"

module chl_stream_mux #(
  parameter type         data_t,
  parameter int unsigned NumIn
) (
  /// Input handshakes.
  input  logic [NumIn-1:0] valid_i,
  output logic [NumIn-1:0] ready_o,
  input  data_t            data_i[NumIn],
  /// Input the output item comes from.
  input  logic [chl_pkg::idx_width(NumIn)-1:0] sel_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumIn);
  localparam int unsigned NumSels  = 2 ** IdxWidth;

  `CHL_STATIC_ASSERT(num_in, NumIn >= 1, "NumIn must be at least 1")

  // The chosen input, one-hot; zero if `sel_i` names none.
  logic [NumIn-1:0] chosen;

  for (genvar i = 0; i < NumIn; i++) begin : gen_in
    assign chosen[i] = (sel_i == IdxWidth'(i));
  end

  assign valid_o = |(chosen & valid_i);
  assign ready_o = chosen & {NumIn{ready_i}};

  // Every value of `sel_i` indexes the data, so none reads past the inputs; a `sel_i` that names
  // no input gets the last input's data, which avoids a cast of `data_t`.
  data_t data[NumSels];

  for (genvar n = 0; n < NumSels; n++) begin : gen_data
    if (n < NumIn) begin : gen_input
      assign data[n] = data_i[n];
    end else begin : gen_padding
      assign data[n] = data_i[NumIn-1];
    end
  end

  assign data_o = data[sel_i];
endmodule
