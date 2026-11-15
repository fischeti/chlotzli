// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_onehot_to_bin`, for `just synth`.

module syn_chl_onehot_to_bin (
  input  logic [36:0] in_i,
  output logic [5:0]  idx_o
);
  chl_onehot_to_bin #(
    .Width(37)
  ) i_onehot_to_bin (
    .in_i (in_i),
    .idx_o(idx_o)
  );
endmodule
