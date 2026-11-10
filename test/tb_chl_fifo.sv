// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_fifo`: runs one bench per depth, in parallel. The depths cover the
// half-throughput single entry, the smallest full-rate FIFO, and both a non-power-of-two and a
// power-of-two ring.

module tb_chl_fifo;
  localparam int unsigned NumBenches         = 4;
  localparam int unsigned Depths[NumBenches] = '{1, 2, 3, 8};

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
    chl_fifo_bench #(
      .Depth(Depths[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all depths");
    $finish;
  end
endmodule
