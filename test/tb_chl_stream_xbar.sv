// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_stream_xbar`: one bench per configuration of sizes, policy and
// implementation, all in parallel. Fails if they have not all finished after `MaxCycles` cycles.

module tb_chl_stream_xbar;
  localparam int unsigned          NumConfigs           = 8;
  localparam int unsigned          MaxCycles            = 100_000;
  localparam int unsigned          NumIns[NumConfigs]   = '{1, 1, 3, 2, 3, 4, 5, 8};
  localparam int unsigned          NumOuts[NumConfigs]  = '{1, 4, 1, 3, 5, 4, 3, 8};
  localparam chl_pkg::arb_policy_e Policies[NumConfigs] = '{
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbFixed,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbFixed,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbFixed
  };
  localparam chl_pkg::stream_arb_impl_e Impls[NumConfigs] = '{
      chl_pkg::StreamArbTree,
      chl_pkg::StreamArbMux,
      chl_pkg::StreamArbTree,
      chl_pkg::StreamArbTree,
      chl_pkg::StreamArbMux,
      chl_pkg::StreamArbMux,
      chl_pkg::StreamArbTree,
      chl_pkg::StreamArbTree
  };

  logic clk, rst_n;
  logic [NumConfigs-1:0] done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end

  for (genvar i = 0; i < NumConfigs; i++) begin : gen_config
    chl_stream_xbar_bench #(
      .NumIn (NumIns[i]),
      .NumOut(NumOuts[i]),
      .Policy(Policies[i]),
      .Impl  (Impls[i])
    ) i_bench (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all sizes, policies and implementations");
    $finish;
  end

  initial begin
    repeat (MaxCycles) @(posedge clk);
    $fatal(1, "benches %b still running after %0d cycles", ~done, MaxCycles);
  end
endmodule
