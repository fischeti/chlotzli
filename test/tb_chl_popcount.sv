// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_popcount`: powers of two and odd widths, one bench each, in parallel.

module tb_chl_popcount;
  localparam int unsigned NumWidths         = 10;
  localparam int unsigned Widths[NumWidths] = '{1, 2, 3, 5, 8, 11, 12, 37, 64, 100};

  logic [NumWidths-1:0] done;

  for (genvar i = 0; i < NumWidths; i++) begin : gen_width
    chl_popcount_bench #(
      .Width(Widths[i])
    ) i_bench (
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all widths");
    $finish;
  end
endmodule
