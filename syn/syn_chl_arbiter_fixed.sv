// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_arbiter` (fixed), for `just synth`.

module syn_chl_arbiter_fixed (
  input  logic       clk_i,
  input  logic       rst_ni,
  input  logic [3:0] req_i,
  output logic       valid_o,
  input  logic       ready_i,
  output logic [3:0] gnt_o,
  output logic [1:0] idx_o
);
  chl_arbiter #(
    .NumReq(4),
    .Policy(chl_pkg::ArbFixed)
  ) i_arbiter (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .req_i  (req_i),
    .valid_o(valid_o),
    .ready_i(ready_i),
    .gnt_o  (gnt_o),
    .idx_o  (idx_o)
  );
endmodule
