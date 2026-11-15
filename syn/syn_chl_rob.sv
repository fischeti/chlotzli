// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_rob`, for `just synth`: 6 slots of 32 bits, a depth that is no power of
// two, with two write ports.

module syn_chl_rob (
  input  logic             clk_i,
  input  logic             rst_ni,
  input  logic             alloc_valid_i,
  output logic             alloc_ready_o,
  output logic [2:0]       alloc_idx_o,
  input  logic [1:0]       wr_valid_i,
  input  logic [1:0][2:0]  wr_idx_i,
  input  logic [1:0][31:0] wr_data_i,
  output logic             valid_o,
  input  logic             ready_i,
  output logic [31:0]      data_o
);
  chl_rob #(
    .data_t(logic [31:0]),
    .Depth (6),
    .NumWr (2)
  ) i_rob (
    .clk_i        (clk_i),
    .rst_ni       (rst_ni),
    .alloc_valid_i(alloc_valid_i),
    .alloc_ready_o(alloc_ready_o),
    .alloc_idx_o  (alloc_idx_o),
    .wr_valid_i   (wr_valid_i),
    .wr_idx_i     (wr_idx_i),
    .wr_data_i    (wr_data_i),
    .valid_o      (valid_o),
    .ready_i      (ready_i),
    .data_o       (data_o)
  );
endmodule
