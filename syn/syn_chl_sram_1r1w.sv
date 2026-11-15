// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_sram_1r1w`, for `just synth`: 48 words of 32 bits with check bits on the
// whole word, and registers after the SRAM and after the decoder. The SRAM comes out as flops.

module syn_chl_sram_1r1w (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        rd_req_i,
  input  logic [5:0]  rd_addr_i,
  output logic        rvalid_o,
  output logic [31:0] rdata_o,
  output logic        ecc_single_o,
  output logic        ecc_double_o,
  input  logic        wr_req_i,
  input  logic [5:0]  wr_addr_i,
  input  logic [31:0] wdata_i
);
  chl_sram_1r1w #(
    .NumWords (48),
    .DataWidth(32),
    .Ecc      (chl_pkg::SramEccSecded),
    .Latency  (3)
  ) i_sram (
    .clk_i       (clk_i),
    .cfg_i       (chl_tech_pkg::SramCfgDefault),
    .status_o    (),
    .rst_ni      (rst_ni),
    .rd_req_i    (rd_req_i),
    .rd_addr_i   (rd_addr_i),
    .rvalid_o    (rvalid_o),
    .rdata_o     (rdata_o),
    .ecc_single_o(ecc_single_o),
    .ecc_double_o(ecc_double_o),
    .wr_req_i    (wr_req_i),
    .wr_addr_i   (wr_addr_i),
    .wdata_i     (wdata_i),
    .be_i        (1'b1)
  );
endmodule
