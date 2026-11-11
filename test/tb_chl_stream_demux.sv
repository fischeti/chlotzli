// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_stream_demux`: runs one bench per number of outputs, in parallel.

module tb_chl_stream_demux;
  localparam int unsigned NumBenches       = 5;
  localparam int unsigned Nums[NumBenches] = '{1, 2, 3, 5, 8};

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
    chl_stream_demux_bench #(
      .NumOut(Nums[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all numbers of outputs");
    $finish;
  end
endmodule
