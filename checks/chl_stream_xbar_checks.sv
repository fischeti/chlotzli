// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_stream_xbar`, bound into every instance: each input keeps its
// `valid_i`, its item and its `sel_i` until its `ready_o` takes it. A `sel_i` that changes
// withdraws the item from one output's arbiter, whose own checks see that too, but only as a
// dropped `valid_i`.

`include "chlotzli/assertions.svh"

module chl_stream_xbar_checks #(
  parameter type         data_t,
  parameter int unsigned NumIn,
  parameter int unsigned NumOut
) (
  input logic             clk_i,
  input logic             rst_ni,
  input logic [NumIn-1:0] valid_i,
  /// The cell's `ready_o`.
  input logic [NumIn-1:0] ready_i,
  input data_t            data_i[NumIn],
  input logic [chl_pkg::idx_width(NumOut)-1:0] sel_i[NumIn]
);
  for (genvar i = 0; i < NumIn; i++) begin : gen_in
    `CHL_ASSERT_STREAM(in, valid_i[i], ready_i[i], data_i[i])
    `CHL_ASSERT_STREAM(in_sel, valid_i[i], ready_i[i], sel_i[i])
  end
endmodule

bind chl_stream_xbar chl_stream_xbar_checks #(
  .data_t(data_t),
  .NumIn (NumIn),
  .NumOut(NumOut)
) i_checks (
  .clk_i  (clk_i),
  .rst_ni (rst_ni),
  .valid_i(valid_i),
  .ready_i(ready_o),
  .data_i (data_i),
  .sel_i  (sel_i)
);
