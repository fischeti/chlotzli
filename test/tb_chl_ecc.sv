// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_ecc_enc` and `chl_ecc_dec`: one bench per data width, in parallel, each with
// the number of check bits a SECDED code of that width needs, as in the usual (39, 32) and
// (72, 64) codes.

module tb_chl_ecc;
  localparam int unsigned NumWidths             = 10;
  localparam int unsigned DataWidths[NumWidths] = '{1, 2, 4, 8, 11, 16, 32, 57, 64, 128};
  localparam int unsigned CheckWidths[NumWidths] = '{3, 4, 4, 5, 5, 6, 7, 7, 8, 9};

  logic [NumWidths-1:0] done;

  for (genvar i = 0; i < NumWidths; i++) begin : gen_width
    chl_ecc_bench #(
      .DataWidth (DataWidths[i]),
      .CheckWidth(CheckWidths[i])
    ) i_bench (
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all data widths");
    $finish;
  end
endmodule
