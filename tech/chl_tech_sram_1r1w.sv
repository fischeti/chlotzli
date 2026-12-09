// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Two-port SRAM of `NumWords` words of `DataWidth` bits, with a read port and a write port on one
// clock, both usable in every cycle. `wr_req_i` writes the bytes of `wdata_i` that `be_i`
// enables, `ByteWidth` bits each, to `wr_addr_i` at the rising edge of `clk_i`, and leaves the
// others. `rd_req_i` reads the word at `rd_addr_i` at the same edge and shows it at `rdata_o` in
// the next cycle; `rdata_o` holds it until the next read.
//
// A read and a write of the same address in one cycle are not allowed, and the checks flag them:
// what such a read returns differs between technologies. A word written in one cycle can be read
// from the next.
//
// What is not stated is undefined, and a design must not rely on what this model happens to do:
// the contents before they are written, `rdata_o` before the first read, and any access at an
// address of `NumWords` or more, which the checks flag. No reset: the contents and `rdata_o` keep
// their values through one.
//
// `cfg_i` and `status_o` carry the technology's own settings and status, of the types in
// `chl_tech_pkg`; a replacement built from several macros gives each the same settings and
// combines their status. When `cfg_i` may change is the technology's to say. The behaviour ignores
// `cfg_i` and keeps `status_o` low.
//
// A technology cell: this is its behaviour, which a technology replaces with its own SRAM through
// an astli override. A replacement keeps the parameters, the ports and the behaviour, building
// the size asked for from its macros, and stops elaboration on a size it cannot build.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_tech_sram_1r1w #(
  parameter int unsigned NumWords,
  parameter int unsigned DataWidth,
  /// Bits per write enable; `DataWidth` for whole words only. Must divide `DataWidth`.
  parameter int unsigned ByteWidth = DataWidth
) (
  input logic clk_i,
  /// The technology's settings, as `chl_tech_pkg` defines them; `SramCfgDefault` where none
  /// are chosen.
  // The behaviour ignores the settings.
  (* astli_allow = "unused-signal" *) input chl_tech_pkg::sram_cfg_t cfg_i,
  /// The technology's status, as `chl_tech_pkg` defines it.
  output chl_tech_pkg::sram_status_t status_o,
  /// Read at the next rising edge of `clk_i`.
  input  logic rd_req_i,
  input  logic [chl_pkg::idx_width(NumWords)-1:0] rd_addr_i,
  /// The word last read, from the cycle after the read.
  output logic [DataWidth-1:0] rdata_o,
  /// Write at the next rising edge of `clk_i`.
  input  logic wr_req_i,
  input  logic [chl_pkg::idx_width(NumWords)-1:0] wr_addr_i,
  input  logic [DataWidth-1:0]           wdata_i,
  /// One enable per `ByteWidth` bits of `wdata_i`, byte 0 in the low bits.
  input  logic [DataWidth/ByteWidth-1:0] be_i
);
  localparam int unsigned NumBytes = DataWidth / ByteWidth;

  `CHL_STATIC_ASSERT(num_words, NumWords >= 1, "NumWords must be at least 1")
  `CHL_STATIC_ASSERT(data_width, DataWidth >= 1, "DataWidth must be at least 1")
  `CHL_STATIC_ASSERT(byte_width, (ByteWidth >= 1) && (DataWidth % ByteWidth == 0),
                     "ByteWidth must divide DataWidth")

  logic [DataWidth-1:0] mem_q[NumWords];
  logic [DataWidth-1:0] rdata_q, rdata_d;
  logic [NumBytes-1:0]  byte_we;

  assign byte_we  = {NumBytes{wr_req_i}} & be_i;
  assign rdata_d  = mem_q[rd_addr_i];
  assign rdata_o  = rdata_q;
  assign status_o = '0;

  // One process for the whole array, so that simulators and synthesis see a memory rather than
  // a flop per word.
  always_ff @(posedge clk_i) begin
    for (int unsigned b = 0; b < NumBytes; b++) begin
      if (byte_we[b]) mem_q[wr_addr_i][b*ByteWidth +: ByteWidth] <= wdata_i[b*ByteWidth +: ByteWidth];
    end
  end

  `CHL_FFLNR(rdata_q, rdata_d, rd_req_i)
endmodule
