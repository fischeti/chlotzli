// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Proof harness for `chl_ecc_enc` and `chl_ecc_dec`, for `just formal`: for every data word and
// every one or two flipped bits of its code word, one `chl_ecc_dec` sees the clean word, one the
// word with one bit flipped, one with two. The clean word decodes to the data with a zero syndrome
// and no flag; one flip is corrected and flagged as single; two are flagged as double. Both cells
// are combinational: the clock only marks the points at which the properties are checked.

`include "chlotzli/assertions.svh"

module fv_chl_ecc #(
  parameter int unsigned DataWidth = 8
) (
  input logic clk_i,
  input logic [DataWidth-1:0] data_i,
  /// The positions in the code word of the flipped bits.
  input logic [chl_pkg::idx_width(chl_pkg::ecc_code_width(DataWidth))-1:0] flip_a_i,
  input logic [chl_pkg::idx_width(chl_pkg::ecc_code_width(DataWidth))-1:0] flip_b_i
);
  localparam int unsigned CheckWidth = chl_pkg::ecc_check_width(DataWidth);
  localparam int unsigned CodeWidth  = chl_pkg::ecc_code_width(DataWidth);

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [CheckWidth-1:0] check_t;
  typedef logic [CodeWidth-1:0] code_t;

  `CHL_ASSUME(flip_a_in_range, int'(flip_a_i) < int'(CodeWidth), "flip_a_i past the code word",
              clk_i, 1'b1)
  `CHL_ASSUME(flip_b_in_range, int'(flip_b_i) < int'(CodeWidth), "flip_b_i past the code word",
              clk_i, 1'b1)
  `CHL_ASSUME(flips_differ, flip_a_i != flip_b_i, "both flips at one position", clk_i, 1'b1)

  code_t        code, flip_a, flip_b;
  code_t [2:0]  received;
  data_t [2:0]  data;
  check_t [2:0] syndrome;
  logic [2:0]   single, double;

  chl_ecc_enc #(
    .DataWidth(DataWidth)
  ) i_enc (
    .data_i(data_i),
    .code_o(code)
  );

  assign flip_a      = code_t'(1) << flip_a_i;
  assign flip_b      = code_t'(1) << flip_b_i;
  // The clean word, one flip and two.
  assign received[0] = code;
  assign received[1] = code ^ flip_a;
  assign received[2] = code ^ flip_a ^ flip_b;

  for (genvar k = 0; k < 3; k++) begin : gen_dec
    chl_ecc_dec #(
      .DataWidth(DataWidth)
    ) i_dec (
      .code_i    (received[k]),
      .data_o    (data[k]),
      .syndrome_o(syndrome[k]),
      .single_o  (single[k]),
      .double_o  (double[k])
    );
  end

  `CHL_ASSERT(data_kept, code[DataWidth-1:0] == data_i,
              "the code word does not start with the data", clk_i, 1'b1)
  `CHL_ASSERT(clean, (data[0] == data_i) && (syndrome[0] == '0) && !single[0] && !double[0],
              "a clean word does not decode to its data without a flag", clk_i, 1'b1)
  `CHL_ASSERT(single, (data[1] == data_i) && single[1] && !double[1],
              "a single flip is not corrected and flagged as single", clk_i, 1'b1)
  `CHL_ASSERT(double, double[2] && !single[2], "a double flip is not flagged as double", clk_i,
              1'b1)
endmodule
