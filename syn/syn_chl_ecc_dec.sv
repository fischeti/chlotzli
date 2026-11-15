// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_ecc_dec`, for `just synth`: the (72, 64) code.

module syn_chl_ecc_dec (
  input  logic [71:0] code_i,
  output logic [63:0] data_o,
  output logic [7:0]  syndrome_o,
  output logic        single_o,
  output logic        double_o
);
  chl_ecc_dec #(
    .DataWidth(64)
  ) i_dec (
    .code_i    (code_i),
    .data_o    (data_o),
    .syndrome_o(syndrome_o),
    .single_o  (single_o),
    .double_o  (double_o)
  );
endmodule
