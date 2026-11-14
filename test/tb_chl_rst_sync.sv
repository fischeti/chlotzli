// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_rst_sync`: runs one bench per number of stages, in parallel. Rising clock
// edges fall at 5, 15, 25 and so on.

module tb_chl_rst_sync;
  localparam int unsigned NumStages         = 3;
  localparam int unsigned Stages[NumStages] = '{2, 3, 4};

  logic clk;
  logic [NumStages-1:0] done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  for (genvar i = 0; i < NumStages; i++) begin : gen_stages
    chl_rst_sync_bench #(
      .Stages(Stages[i])
    ) i_bench (
      .clk_i (clk),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all stage counts");
    $finish;
  end
endmodule
