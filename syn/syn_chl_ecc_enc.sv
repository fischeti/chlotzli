// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_ecc_enc`, for `just synth`: the (72, 64) code.

module syn_chl_ecc_enc (
  input  logic [63:0] data_i,
  output logic [71:0] code_o
);
  chl_ecc_enc #(
    .DataWidth(64)
  ) i_enc (
    .data_i(data_i),
    .code_o(code_o)
  );
endmodule
