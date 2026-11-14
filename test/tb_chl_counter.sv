// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_counter`: runs one bench per width, each with its own reset value, in
// parallel.

module tb_chl_counter;
  localparam int unsigned NumBenches         = 5;
  localparam int unsigned Widths[NumBenches] = '{1, 2, 3, 8, 16};
  // Reset values, one zero among them.
  localparam int unsigned Resets[NumBenches] = '{1, 2, 5, 165, 0};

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
    chl_counter_bench #(
      .Width     (Widths[i]),
      .ResetValue(Resets[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all widths and reset values");
    $finish;
  end
endmodule
