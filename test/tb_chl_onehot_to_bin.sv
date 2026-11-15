// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_onehot_to_bin`: powers of two and odd widths, one bench each, in parallel.

module tb_chl_onehot_to_bin;
  localparam int unsigned NumWidths         = 11;
  localparam int unsigned Widths[NumWidths] = '{1, 2, 3, 4, 5, 8, 13, 32, 37, 64, 100};

  logic [NumWidths-1:0] done;

  for (genvar i = 0; i < NumWidths; i++) begin : gen_width
    chl_onehot_to_bin_bench #(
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
