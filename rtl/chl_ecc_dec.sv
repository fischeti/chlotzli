// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Decoder of the SECDED code of `chl_ecc_enc` with the same `DataWidth`: corrects any one flipped
// bit of `code_i` and detects any two.
//
// The syndrome is the received check bits XOR those of the received data, from a `chl_ecc_enc`:
// zero without an error, the flipped bit's column of the check matrix with one, and nonzero with
// an even weight with two. So `single_o` is the parity of the syndrome; a data bit whose column
// matches it is flipped back, and a flipped check bit needs nothing, as `data_o` has no check
// bits. `double_o` flags two errors, which it cannot correct: `data_o` is then the data as
// received. Three or more errors may look like none or like one, and be miscorrected.
//
// Purely combinational: an encoder's XOR trees, then one compare of the syndrome per data bit.

`include "chlotzli/assertions.svh"

module chl_ecc_dec #(
  parameter int unsigned DataWidth
) (
  /// `{check bits, data}`, as `chl_ecc_enc` makes it.
  input  logic [chl_pkg::ecc_code_width(DataWidth)-1:0] code_i,
  /// The data, with a single error corrected.
  output logic [DataWidth-1:0] data_o,
  /// Zero without an error; otherwise the column of a single error.
  output logic [chl_pkg::ecc_check_width(DataWidth)-1:0] syndrome_o,
  /// One bit was flipped, and is corrected.
  output logic single_o,
  /// Two bits were flipped; `data_o` is wrong.
  output logic double_o
);
  localparam int unsigned CheckWidth = chl_pkg::ecc_check_width(DataWidth);
  localparam int unsigned CodeWidth  = chl_pkg::ecc_code_width(DataWidth);

  typedef logic [CheckWidth-1:0] check_t;

  `CHL_STATIC_ASSERT(data_width, DataWidth >= 1 && CheckWidth != 0,
                     "DataWidth must be from 1 to 2^15 - 16")

  logic [DataWidth-1:0] data;
  check_t check, syndrome;
  logic [CodeWidth-1:0] recoded;

  assign data  = code_i[DataWidth-1:0];
  assign check = code_i[CodeWidth-1:DataWidth];

  chl_ecc_enc #(
    .DataWidth(DataWidth)
  ) i_recode (
    .data_i(data),
    .code_o(recoded)
  );

  assign syndrome = check ^ recoded[CodeWidth-1:DataWidth];

  for (genvar j = 0; j < DataWidth; j++) begin : gen_correct
    localparam check_t Column = check_t'(chl_pkg::ecc_column(CheckWidth, j));

    assign data_o[j] = data[j] ^ (syndrome == Column);
  end

  assign syndrome_o = syndrome;
  assign single_o   = ^syndrome;
  assign double_o   = (syndrome != '0) && !single_o;
endmodule
