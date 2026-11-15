// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_credit_tx` and `chl_credit_rx`: per number of link and return stages, one
// bench with just enough credits for full throughput, one with a credit less, and one with a
// single credit, all in parallel. Fails if they have not all finished after `MaxCycles` cycles.

module tb_chl_credit;
  localparam int unsigned NumDelays            = 6;
  localparam int unsigned MaxCycles            = 200_000;
  localparam int unsigned FwdStages[NumDelays] = '{0, 1, 0, 2, 4, 3};
  localparam int unsigned RetStages[NumDelays] = '{0, 0, 1, 3, 1, 3};

  logic clk, rst_n;
  logic [NumDelays-1:0][2:0] done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end

  for (genvar i = 0; i < NumDelays; i++) begin : gen_delay
    localparam int unsigned RoundTrip  = chl_pkg::credit_round_trip(FwdStages[i], RetStages[i]);
    localparam int unsigned Credits[3] = '{RoundTrip, RoundTrip - 1, 1};

    for (genvar c = 0; c < 3; c++) begin : gen_credits
      chl_credit_bench #(
        .FwdStages (FwdStages[i]),
        .RetStages (RetStages[i]),
        .NumCredits(Credits[c])
      ) i_bench (
        .clk_i (clk),
        .rst_ni(rst_n),
        .done_o(done[i][c])
      );
    end
  end

  initial begin
    wait (&done);
    $display("PASS: all delays and credit counts");
    $finish;
  end

  initial begin
    repeat (MaxCycles) @(posedge clk);
    $fatal(1, "benches %b still running after %0d cycles", ~done, MaxCycles);
  end
endmodule
