// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_tech_sram_1rw`, for `just synth`: 64 words of four bytes. The
// behaviour comes out as flops, which shows that it synthesizes, not what a macro would cost.

module syn_chl_tech_sram_1rw (
  input  logic        clk_i,
  input  logic        req_i,
  input  logic        we_i,
  input  logic [5:0]  addr_i,
  input  logic [31:0] wdata_i,
  input  logic [3:0]  be_i,
  output logic [31:0] rdata_o
);
  chl_tech_sram_1rw #(
    .NumWords (64),
    .DataWidth(32),
    .ByteWidth(8)
  ) i_sram (
    .clk_i   (clk_i),
    .cfg_i   (chl_tech_pkg::SramCfgDefault),
    .status_o(),
    .req_i   (req_i),
    .we_i    (we_i),
    .addr_i  (addr_i),
    .wdata_i (wdata_i),
    .be_i    (be_i),
    .rdata_o (rdata_o)
  );
endmodule
