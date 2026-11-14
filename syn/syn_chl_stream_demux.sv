// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_demux`, for `just synth`.

module syn_chl_stream_demux (
  input  logic       valid_i,
  output logic       ready_o,
  input  logic [2:0] sel_i,
  output logic [4:0] valid_o,
  input  logic [4:0] ready_i
);
  chl_stream_demux #(
    .NumOut(5)
  ) i_demux (
    .valid_i(valid_i),
    .ready_o(ready_o),
    .sel_i  (sel_i),
    .valid_o(valid_o),
    .ready_i(ready_i)
  );
endmodule
