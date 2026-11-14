// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_rst_sync`, for `just synth`.

module syn_chl_rst_sync (
  input  logic clk_i,
  input  logic rst_ni,
  output logic rst_no
);
  chl_rst_sync #(
    .Stages(2)
  ) i_rst_sync (
    .clk_i (clk_i),
    .rst_ni(rst_ni),
    .rst_no(rst_no)
  );
endmodule
