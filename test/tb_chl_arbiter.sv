// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_arbiter`: runs one bench per size and policy, in parallel. The sizes cover a
// single request, non-powers of two, and powers of two.

module tb_chl_arbiter;
  localparam int unsigned          NumBenches           = 7;
  localparam int unsigned          NumReqs[NumBenches]  = '{1, 2, 3, 5, 8, 4, 7};
  localparam chl_pkg::arb_policy_e Policies[NumBenches] = '{
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbFixed,
      chl_pkg::ArbFixed
  };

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
    chl_arbiter_bench #(
      .NumReq(NumReqs[i]),
      .Policy(Policies[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all sizes and policies");
    $finish;
  end
endmodule
