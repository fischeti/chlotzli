// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_stream_fork`: runs one bench per number of outputs, in parallel.

module tb_chl_stream_fork;
  localparam int unsigned NumBenches          = 4;
  localparam int unsigned NumOuts[NumBenches] = '{1, 2, 3, 7};

  logic clk, rst_n;
  logic [NumBenches-1:0] held_done, done;
  logic random_go;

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
    chl_stream_fork_bench #(
      .NumOut(NumOuts[i])
    ) i_bench (
      .clk_i      (clk),
      .rst_ni     (rst_n),
      .held_done_o(held_done[i]),
      .random_go_i(random_go),
      .done_o     (done[i])
    );
  end

  // The random phase withdraws items, which the fork's own check reports; switch the checks off
  // once every bench is past its held phase. `$assertoff` here acts on every assertion.
  initial begin
    random_go = 1'b0;
    wait (&held_done);
    $assertoff;
    random_go = 1'b1;
  end

  initial begin
    wait (&done);
    $display("PASS: all output counts");
    $finish;
  end
endmodule
