// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Two-port SRAM of `NumWords` words of `DataWidth` bits on a `chl_tech_sram_1r1w`, with error
// correction and a read latency of choice. `wr_req_i` writes the bytes of `wdata_i` that `be_i`
// enables, `ByteWidth` bits each, to `wr_addr_i`. `rd_req_i` reads `rd_addr_i`; its word comes
// at `rdata_o` with `rvalid_o`, `Latency` cycles later, and holds until the next one; there is no
// backpressure. A read and a write may go in every cycle, but not of the same address in one, as
// in `chl_tech_sram_1r1w`, whose checks flag it.
//
// With `Ecc` set to `SramEccSecded`, every byte is stored with the check bits of `chl_ecc_enc`,
// so a byte write is still one write. A read corrects one flipped bit per byte and flags it with
// `ecc_single_o`; two in a byte are flagged with `ecc_double_o`, and that byte is wrong. Bytes
// never written hold no valid code and may raise either flag, so write a word before reading it.
// `ByteWidth = DataWidth` gives the fewest check bits, such as 7 for 32 bits.
//
// With `Latency` 2 or more, the first extra register follows the SRAM and the others the decoder;
// see `chl_sram_read`. The contents, as the SRAM's, are undefined until written and keep their
// values through a reset; `rst_ni` resets only `rvalid_o`.
//
// `cfg_i` and `status_o` carry the technology's SRAM settings and status, of the types in
// `chl_tech_pkg`, to and from the SRAM as they are.

`include "chlotzli/assertions.svh"

module chl_sram_1r1w #(
  parameter int unsigned        NumWords,
  parameter int unsigned        DataWidth,
  /// Bits per write enable, each with its own check bits; `DataWidth` for whole words only. Must
  /// divide `DataWidth`.
  parameter int unsigned        ByteWidth = DataWidth,
  parameter chl_pkg::sram_ecc_e Ecc       = chl_pkg::SramEccNone,
  /// Cycles from a read to its word, at least 1.
  parameter int unsigned        Latency   = 1
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// The technology's SRAM settings, passed on to the SRAM; `chl_tech_pkg::SramCfgDefault` where
  /// none are chosen.
  input  chl_tech_pkg::sram_cfg_t    cfg_i,
  /// The technology's SRAM status, from the SRAM.
  output chl_tech_pkg::sram_status_t status_o,
  /// Read in this cycle.
  input  logic rd_req_i,
  input  logic [chl_pkg::idx_width(NumWords)-1:0] rd_addr_i,
  /// The word of a read is at `rdata_o`, `Latency` cycles after it.
  output logic rvalid_o,
  /// The word last read, corrected.
  output logic [DataWidth-1:0] rdata_o,
  /// One byte or more of `rdata_o` had a flipped bit, which is corrected.
  output logic ecc_single_o,
  /// One byte or more of `rdata_o` had two flipped bits and is wrong.
  output logic ecc_double_o,
  /// Write in this cycle.
  input  logic wr_req_i,
  input  logic [chl_pkg::idx_width(NumWords)-1:0] wr_addr_i,
  input  logic [DataWidth-1:0]           wdata_i,
  /// One enable per `ByteWidth` bits of `wdata_i`, byte 0 in the low bits.
  input  logic [DataWidth/ByteWidth-1:0] be_i
);
  localparam int unsigned NumBytes  = DataWidth / ByteWidth;
  localparam int unsigned CodeWidth = chl_pkg::sram_code_width(DataWidth, ByteWidth, Ecc);
  localparam int unsigned GranWidth = CodeWidth / NumBytes;

  `CHL_STATIC_ASSERT(byte_width, (ByteWidth >= 1) && (DataWidth % ByteWidth == 0),
                     "ByteWidth must divide DataWidth")

  logic [CodeWidth-1:0] wcode, rcode;

  for (genvar b = 0; b < NumBytes; b++) begin : gen_byte
    if (Ecc == chl_pkg::SramEccSecded) begin : gen_ecc
      chl_ecc_enc #(
        .DataWidth(ByteWidth)
      ) i_enc (
        .data_i(wdata_i[b*ByteWidth +: ByteWidth]),
        .code_o(wcode[b*GranWidth +: GranWidth])
      );
    end else begin : gen_plain
      assign wcode[b*GranWidth +: GranWidth] = wdata_i[b*ByteWidth +: ByteWidth];
    end
  end

  chl_tech_sram_1r1w #(
    .NumWords (NumWords),
    .DataWidth(CodeWidth),
    .ByteWidth(GranWidth)
  ) i_sram (
    .clk_i    (clk_i),
    .cfg_i    (cfg_i),
    .status_o (status_o),
    .rd_req_i (rd_req_i),
    .rd_addr_i(rd_addr_i),
    .rdata_o  (rcode),
    .wr_req_i (wr_req_i),
    .wr_addr_i(wr_addr_i),
    .wdata_i  (wcode),
    .be_i     (be_i)
  );

  chl_sram_read #(
    .DataWidth(DataWidth),
    .ByteWidth(ByteWidth),
    .Ecc      (Ecc),
    .Latency  (Latency)
  ) i_read (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .read_i  (rd_req_i),
    .code_i  (rcode),
    .rvalid_o(rvalid_o),
    .rdata_o (rdata_o),
    .single_o(ecc_single_o),
    .double_o(ecc_double_o)
  );
endmodule
