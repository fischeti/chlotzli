// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_sync`: runs one bench per number of stages and reset value, in parallel.

module tb_chl_sync;
  localparam int unsigned NumStages         = 3;
  localparam int unsigned Stages[NumStages] = '{2, 3, 4};

  logic clk;
  logic [NumStages-1:0][1:0] done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  for (genvar i = 0; i < NumStages; i++) begin : gen_stages
    for (genvar r = 0; r < 2; r++) begin : gen_reset
      chl_sync_bench #(
        .Stages    (Stages[i]),
        .ResetValue(1'(r))
      ) i_bench (
        .clk_i (clk),
        .done_o(done[i][r])
      );
    end
  end

  initial begin
    wait (&done);
    $display("PASS: all stage counts and reset values");
    $finish;
  end
endmodule
