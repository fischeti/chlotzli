// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_tech_sram_1r1w`, for `just synth`: 48 words of two bytes, a depth that
// is no power of two. The behaviour comes out as flops, which shows that it synthesizes, not what
// a macro would cost.

module syn_chl_tech_sram_1r1w (
  input  logic        clk_i,
  input  logic        rd_req_i,
  input  logic [5:0]  rd_addr_i,
  output logic [15:0] rdata_o,
  input  logic        wr_req_i,
  input  logic [5:0]  wr_addr_i,
  input  logic [15:0] wdata_i,
  input  logic [1:0]  be_i
);
  chl_tech_sram_1r1w #(
    .NumWords (48),
    .DataWidth(16),
    .ByteWidth(8)
  ) i_sram (
    .clk_i    (clk_i),
    .cfg_i    (chl_tech_pkg::SramCfgDefault),
    .status_o (),
    .rd_req_i (rd_req_i),
    .rd_addr_i(rd_addr_i),
    .rdata_o  (rdata_o),
    .wr_req_i (wr_req_i),
    .wr_addr_i(wr_addr_i),
    .wdata_i  (wdata_i),
    .be_i     (be_i)
  );
endmodule
