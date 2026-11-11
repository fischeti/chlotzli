// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_arbiter_weighted`: runs one bench per size and weight width, in parallel.
// `WeightWidth = 1` allows only weights 0 and 1, so that bench is plain round robin.

module tb_chl_arbiter_weighted;
  localparam int unsigned NumBenches          = 5;
  localparam int unsigned NumReqs[NumBenches] = '{1, 3, 4, 5, 8};
  localparam int unsigned WeightWidths[NumBenches] = '{2, 3, 1, 3, 4};

  logic clk, rst_n;
  logic [NumBenches-1:0] done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end

  for (genvar i = 0; i < NumBenches; i++) begin : gen_bench
    chl_arbiter_weighted_bench #(
      .NumReq     (NumReqs[i]),
      .WeightWidth(WeightWidths[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all sizes and weight widths");
    $finish;
  end
endmodule
