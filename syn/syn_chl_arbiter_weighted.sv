// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_arbiter_weighted`, for `just synth`.

module syn_chl_arbiter_weighted (
  input  logic            clk_i,
  input  logic            rst_ni,
  input  logic [4:0]      req_i,
  input  logic [4:0][2:0] weight_i,
  output logic            valid_o,
  input  logic            ready_i,
  output logic [4:0]      gnt_o,
  output logic [2:0]      idx_o
);
  chl_arbiter_weighted #(
    .NumReq     (5),
    .WeightWidth(3)
  ) i_arbiter (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .req_i   (req_i),
    .weight_i(weight_i),
    .valid_o (valid_o),
    .ready_i (ready_i),
    .gnt_o   (gnt_o),
    .idx_o   (idx_o)
  );
endmodule
