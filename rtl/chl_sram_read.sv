// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Read side of `chl_sram_1rw` and `chl_sram_1r1w`: takes the words a `chl_tech_sram_*` reads, the
// cycle after each read, decodes them as `Ecc` says, and pipelines them so that `rvalid_o` and the
// word come `Latency` cycles after the read. `rdata_o` and the error flags hold until the next
// word comes, as the SRAM's output does.
//
// With `Latency` 2 or more, the first register takes the SRAM's output as it is, before the
// decoder, since a macro's output comes late in the cycle; any further ones follow the decoder.
// Every register loads only with a word, so it holds otherwise.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_sram_read #(
  parameter int unsigned        DataWidth,
  parameter int unsigned        ByteWidth,
  parameter chl_pkg::sram_ecc_e Ecc,
  parameter int unsigned        Latency
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// A read at the SRAM, in the cycle it asks.
  input  logic read_i,
  /// The SRAM's read data, from the cycle after the read.
  input  logic [chl_pkg::sram_code_width(DataWidth, ByteWidth, Ecc)-1:0] code_i,
  /// The word of a read is at `rdata_o`, `Latency` cycles after it.
  output logic rvalid_o,
  /// The word last read, corrected.
  output logic [DataWidth-1:0] rdata_o,
  /// One byte or more had a flipped bit, which is corrected.
  output logic single_o,
  /// One byte or more had two flipped bits; those bytes of `rdata_o` are wrong.
  output logic double_o
);
  localparam int unsigned NumBytes  = DataWidth / ByteWidth;
  localparam int unsigned CodeWidth = chl_pkg::sram_code_width(DataWidth, ByteWidth, Ecc);
  localparam int unsigned GranWidth = CodeWidth / NumBytes;

  `CHL_STATIC_ASSERT(latency, Latency >= 1, "Latency must be at least 1")

  typedef struct packed {
    logic [DataWidth-1:0] data;
    logic err_single;
    logic err_double;
  } word_t;

  // `valid_q[i]`: a read was `i + 1` cycles ago.
  logic [Latency-1:0] valid_q, valid_d;

  if (Latency == 1) begin : gen_valid_one
    assign valid_d = read_i;
  end else begin : gen_valid_chain
    assign valid_d = {valid_q[Latency-2:0], read_i};
  end

  `CHL_FF(valid_q, valid_d, '0)

  assign rvalid_o = valid_q[Latency-1];

  // The SRAM's output, through a register first with `Latency` 2 or more.
  logic [CodeWidth-1:0] code;

  if (Latency >= 2) begin : gen_code_reg
    logic [CodeWidth-1:0] code_q;
    `CHL_FFLNR(code_q, code_i, valid_q[0])
    assign code = code_q;
  end else begin : gen_code_wire
    assign code = code_i;
  end

  // Decoded, byte by byte.
  logic [NumBytes-1:0] err_single, err_double;
  word_t decoded;

  for (genvar b = 0; b < NumBytes; b++) begin : gen_byte
    if (Ecc == chl_pkg::SramEccSecded) begin : gen_ecc
      chl_ecc_dec #(
        .DataWidth(ByteWidth)
      ) i_dec (
        .code_i    (code[b*GranWidth +: GranWidth]),
        .data_o    (decoded.data[b*ByteWidth +: ByteWidth]),
        .syndrome_o(),
        .single_o  (err_single[b]),
        .double_o  (err_double[b])
      );
    end else begin : gen_plain
      assign decoded.data[b*ByteWidth +: ByteWidth] = code[b*GranWidth +: GranWidth];
      assign err_single[b] = 1'b0;
      assign err_double[b] = 1'b0;
    end
  end

  assign decoded.err_single = |err_single;
  assign decoded.err_double = |err_double;

  // The decoded word, through the remaining `Latency - 2` registers.
  word_t word;

  if (Latency >= 3) begin : gen_word_regs
    word_t word_q[Latency-2];
    word_t word_d[Latency-2];
    for (genvar k = 0; k < Latency - 2; k++) begin : gen_stage
      if (k == 0) begin : gen_first
        assign word_d[k] = decoded;
      end else begin : gen_next
        assign word_d[k] = word_q[k-1];
      end
      `CHL_FFLNR(word_q[k], word_d[k], valid_q[k+1])
    end
    assign word = word_q[Latency-3];
  end else begin : gen_word_wire
    assign word = decoded;
  end

  assign rdata_o  = word.data;
  assign single_o = word.err_single;
  assign double_o = word.err_double;
endmodule
