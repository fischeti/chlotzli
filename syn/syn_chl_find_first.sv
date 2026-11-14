// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_find_first`, for `just synth`.

module syn_chl_find_first (
  input  logic [36:0] in_i,
  output logic        found_o,
  output logic [5:0]  idx_o
);
  chl_find_first #(
    .Width(37),
    .Dir  (chl_pkg::FindFromMsb),
    .Value(chl_pkg::FindZero)
  ) i_find_first (
    .in_i   (in_i),
    .found_o(found_o),
    .idx_o  (idx_o)
  );
endmodule
