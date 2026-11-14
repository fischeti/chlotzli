// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Connects `NumIn` valid/ready streams to `NumOut`: each input item goes to the output its
// `sel_i` names, and each output takes one item at a time from the inputs that offer it one, as
// `chl_stream_arbiter` with `Policy` and `Impl` would choose. `idx_o` names the input an output's
// item comes from. Every output chooses on its own, so items to different outputs pass in the same
// cycle, and items of one input keep their order.
//
// `sel_i` belongs to the item: like the item, it must hold while it is offered until `ready_o`
// takes it. A `sel_i` of `NumOut` or more names no output: the item is offered nowhere, so its
// input waits rather than dropping it.
//
// A `chl_stream_demux` per input sends its handshake to the chosen output; a
// `chl_stream_arbiter` per output picks among the inputs. As in those cells, `valid_o`, `data_o`
// and `idx_o` depend combinationally on the inputs, and each `ready_o` on every `valid_i` and
// `sel_i` and on the `ready_i`s; nothing reaches a `valid_o` from a `ready_i`. Put a `chl_cut` on
// either side to break these paths.

`include "chlotzli/assertions.svh"

module chl_stream_xbar #(
  parameter type         data_t,
  parameter int unsigned NumIn,
  parameter int unsigned NumOut,
  parameter chl_pkg::arb_policy_e      Policy = chl_pkg::ArbRoundRobin,
  parameter chl_pkg::stream_arb_impl_e Impl   = chl_pkg::StreamArbTree
) (
  input  logic             clk_i,
  input  logic             rst_ni,
  /// Input handshakes.
  input  logic [NumIn-1:0] valid_i,
  output logic [NumIn-1:0] ready_o,
  input  data_t            data_i[NumIn],
  /// Output each input item goes to.
  input  logic [chl_pkg::idx_width(NumOut)-1:0] sel_i[NumIn],
  /// Output handshakes.
  output logic [NumOut-1:0] valid_o,
  input  logic [NumOut-1:0] ready_i,
  output data_t             data_o[NumOut],
  /// Input each output item comes from; meaningless while its `valid_o` is low.
  output logic [chl_pkg::idx_width(NumIn)-1:0] idx_o[NumOut]
);
  `CHL_STATIC_ASSERT(num_in, NumIn >= 1, "NumIn must be at least 1")
  `CHL_STATIC_ASSERT(num_out, NumOut >= 1, "NumOut must be at least 1")

  // Input `i` offering to output `o`, and output `o` taking from input `i`, indexed by the input
  // on the demux side and by the output on the arbiter side.
  logic [NumIn-1:0][NumOut-1:0] demux_valid, demux_ready;
  logic [NumOut-1:0][NumIn-1:0] arb_valid, arb_ready;

  for (genvar i = 0; i < NumIn; i++) begin : gen_in
    chl_stream_demux #(
      .NumOut(NumOut)
    ) i_demux (
      .valid_i(valid_i[i]),
      .ready_o(ready_o[i]),
      .sel_i  (sel_i[i]),
      .valid_o(demux_valid[i]),
      .ready_i(demux_ready[i])
    );

    for (genvar o = 0; o < NumOut; o++) begin : gen_link
      assign arb_valid[o][i]   = demux_valid[i][o];
      assign demux_ready[i][o] = arb_ready[o][i];
    end
  end

  for (genvar o = 0; o < NumOut; o++) begin : gen_out
    chl_stream_arbiter #(
      .data_t(data_t),
      .NumIn (NumIn),
      .Policy(Policy),
      .Impl  (Impl)
    ) i_arbiter (
      .clk_i  (clk_i),
      .rst_ni (rst_ni),
      .valid_i(arb_valid[o]),
      .ready_o(arb_ready[o]),
      .data_i (data_i),
      .valid_o(valid_o[o]),
      .ready_i(ready_i[o]),
      .data_o (data_o[o]),
      .idx_o  (idx_o[o])
    );
  end
endmodule
