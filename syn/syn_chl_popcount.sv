// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_popcount`, for `just synth`.

module syn_chl_popcount (
  input  logic [36:0] in_i,
  output logic [5:0]  count_o
);
  chl_popcount #(
    .Width(37)
  ) i_popcount (
    .in_i   (in_i),
    .count_o(count_o)
  );
endmodule
