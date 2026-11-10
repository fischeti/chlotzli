// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_find_first`: powers of two and odd widths, from both ends.

module tb_chl_find_first;
  localparam int unsigned NumWidths         = 7;
  localparam int unsigned Widths[NumWidths] = '{1, 2, 3, 8, 11, 37, 64};

  logic [NumWidths-1:0] done_lsb, done_msb;

  for (genvar i = 0; i < NumWidths; i++) begin : gen_width
    chl_find_first_bench #(
      .Width(Widths[i]),
      .Dir  (chl_pkg::FindFromLsb)
    ) i_lsb (
      .done_o(done_lsb[i])
    );

    chl_find_first_bench #(
      .Width(Widths[i]),
      .Dir  (chl_pkg::FindFromMsb)
    ) i_msb (
      .done_o(done_msb[i])
    );
  end

  initial begin
    wait ((&done_lsb) && (&done_msb));
    $display("PASS: all widths and directions");
    $finish;
  end
endmodule
