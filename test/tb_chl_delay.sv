// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_delay`: runs one bench per number of stages, in parallel.

module tb_chl_delay;
  localparam int unsigned NumBenches         = 5;
  localparam int unsigned Stages[NumBenches] = '{0, 1, 2, 3, 7};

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
    chl_delay_bench #(
      .Stages(Stages[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all stage counts");
    $finish;
  end
endmodule
