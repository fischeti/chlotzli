// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Encoder of a SECDED code, such as for a memory: adds check bits to `DataWidth` data bits so that
// `chl_ecc_dec` corrects any one flipped bit of the code word and detects any two. The code word
// keeps the data as it is in its low bits, with the check bits above: `code_o[DataWidth-1:0]` is
// `data_i`. `chl_pkg::ecc_check_width` gives the number of check bits, such as 7 for 32 data bits
// and 8 for 64.
//
// A Hsiao code: every column of the check matrix has odd weight, so a single error leaves a
// syndrome of odd weight and a double one a nonzero syndrome of even weight, without an overall
// parity bit. Each check bit is the XOR of the data bits that `chl_pkg::ecc_column` says it
// covers. Purely combinational.

`include "chlotzli/assertions.svh"

module chl_ecc_enc #(
  parameter int unsigned DataWidth
) (
  input  logic [DataWidth-1:0] data_i,
  /// `{check bits, data_i}`.
  output logic [chl_pkg::ecc_code_width(DataWidth)-1:0] code_o
);
  localparam int unsigned CheckWidth = chl_pkg::ecc_check_width(DataWidth);

  `CHL_STATIC_ASSERT(data_width, DataWidth >= 1 && CheckWidth != 0,
                     "DataWidth must be from 1 to 2^15 - 16")

  // The data bits that check bit `r` covers.
  function automatic logic [DataWidth-1:0] covered(int unsigned r);
    logic [DataWidth-1:0] mask;
    logic [15:0]          column;
    for (int unsigned j = 0; j < DataWidth; j++) begin
      column  = chl_pkg::ecc_column(CheckWidth, j);
      mask[j] = column[r];
    end
    return mask;
  endfunction

  logic [CheckWidth-1:0] check;

  // A parameter, so that the mask is worked out once, at elaboration; a call in the `assign` would
  // run again whenever `data_i` changes in some simulators.
  for (genvar r = 0; r < CheckWidth; r++) begin : gen_check
    localparam logic [DataWidth-1:0] Covered = covered(r);

    assign check[r] = ^(data_i & Covered);
  end

  assign code_o = {check, data_i};
endmodule
