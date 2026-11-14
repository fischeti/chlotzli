// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_lfsr`: runs one bench per width, in parallel. Widths 2 to 18 run their whole
// period; a few wider ones, up to 64, run part of it.

module tb_chl_lfsr;
  localparam int unsigned NumBenches         = 22;
  localparam int unsigned Widths[NumBenches] = '{
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      24,
      31,
      32,
      48,
      64
  };

  // Reset values to cut to each width: 1, or a pattern with low bits set.
  localparam logic [63:0] Resets[2] = '{64'h1, 64'ha5a5_5a5a_dead_beef};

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
    chl_lfsr_bench #(
      .Width     (Widths[i]),
      .ResetValue(Resets[i%2])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all widths");
    $finish;
  end
endmodule
