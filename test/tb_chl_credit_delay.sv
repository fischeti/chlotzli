// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_credit_delay`: runs one bench per number of link and return stages, in
// parallel.

module tb_chl_credit_delay;
  localparam int unsigned NumBenches            = 6;
  localparam int unsigned FwdStages[NumBenches] = '{0, 1, 0, 1, 2, 7};
  localparam int unsigned RetStages[NumBenches] = '{0, 0, 1, 1, 3, 2};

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
    chl_credit_delay_bench #(
      .FwdStages(FwdStages[i]),
      .RetStages(RetStages[i])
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
