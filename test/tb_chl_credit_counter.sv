// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_credit_counter`: runs one bench per number of credits, in parallel.

module tb_chl_credit_counter;
  localparam int unsigned NumBenches          = 6;
  localparam int unsigned Credits[NumBenches] = '{1, 2, 3, 5, 8, 16};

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
    chl_credit_counter_bench #(
      .NumCredits(Credits[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all numbers of credits");
    $finish;
  end
endmodule
