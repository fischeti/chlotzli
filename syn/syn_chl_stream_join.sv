// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_stream_join`, for `just synth`.

module syn_chl_stream_join (
  input  logic [2:0] valid_i,
  output logic [2:0] ready_o,
  output logic       valid_o,
  input  logic       ready_i
);
  chl_stream_join #(
    .NumIn(3)
  ) i_join (
    .valid_i(valid_i),
    .ready_o(ready_o),
    .valid_o(valid_o),
    .ready_i(ready_i)
  );
endmodule
