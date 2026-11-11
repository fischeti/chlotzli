// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_find_first`: powers of two and odd widths, from both ends, for ones and zeros.

module tb_chl_find_first;
  localparam int unsigned NumWidths         = 7;
  localparam int unsigned Widths[NumWidths] = '{1, 2, 3, 8, 11, 37, 64};

  // One bench per width, direction (bit 0) and value (bit 1).
  logic [NumWidths-1:0][3:0] done;

  for (genvar i = 0; i < NumWidths; i++) begin : gen_width
    for (genvar c = 0; c < 4; c++) begin : gen_case
      chl_find_first_bench #(
        .Width(Widths[i]),
        .Dir  (c[0] ? chl_pkg::FindFromMsb : chl_pkg::FindFromLsb),
        .Value(c[1] ? chl_pkg::FindZero : chl_pkg::FindOne)
      ) i_bench (
        .done_o(done[i][c])
      );
    end
  end

  initial begin
    wait (&done);
    $display("PASS: all widths, directions and values");
    $finish;
  end
endmodule
