// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_sram_1rw`, for `just synth`: 64 words of four bytes, each with its own
// check bits, and a register after the SRAM. The SRAM comes out as flops.

module syn_chl_sram_1rw (
  input  logic        clk_i,
  input  logic        rst_ni,
  input  logic        req_i,
  input  logic        we_i,
  input  logic [5:0]  addr_i,
  input  logic [31:0] wdata_i,
  input  logic [3:0]  be_i,
  output logic        rvalid_o,
  output logic [31:0] rdata_o,
  output logic        ecc_single_o,
  output logic        ecc_double_o
);
  chl_sram_1rw #(
    .NumWords (64),
    .DataWidth(32),
    .ByteWidth(8),
    .Ecc      (chl_pkg::SramEccSecded),
    .Latency  (2)
  ) i_sram (
    .clk_i       (clk_i),
    .cfg_i       (chl_tech_pkg::SramCfgDefault),
    .status_o    (),
    .rst_ni      (rst_ni),
    .req_i       (req_i),
    .we_i        (we_i),
    .addr_i      (addr_i),
    .wdata_i     (wdata_i),
    .be_i        (be_i),
    .rvalid_o    (rvalid_o),
    .rdata_o     (rdata_o),
    .ecc_single_o(ecc_single_o),
    .ecc_double_o(ecc_double_o)
  );
endmodule
