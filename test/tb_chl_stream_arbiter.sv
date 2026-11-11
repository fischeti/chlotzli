// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_stream_arbiter`: per size and policy, one stream bench for each
// implementation and one bench that runs both side by side, all in parallel.

module tb_chl_stream_arbiter;
  localparam int unsigned          NumConfigs           = 6;
  localparam int unsigned          NumIns[NumConfigs]   = '{1, 3, 5, 8, 4, 6};
  localparam chl_pkg::arb_policy_e Policies[NumConfigs] = '{
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbRoundRobin,
      chl_pkg::ArbFixed,
      chl_pkg::ArbFixed
  };

  logic clk, rst_n;
  logic [NumConfigs-1:0] done_mux, done_tree, done_equiv;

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
    chl_stream_arbiter_bench #(
      .NumIn (NumIns[i]),
      .Policy(Policies[i]),
      .Impl  (chl_pkg::StreamArbMux)
    ) i_mux (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done_mux[i])
    );

    chl_stream_arbiter_bench #(
      .NumIn (NumIns[i]),
      .Policy(Policies[i]),
      .Impl  (chl_pkg::StreamArbTree)
    ) i_tree (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done_tree[i])
    );

    chl_stream_arbiter_equiv_bench #(
      .NumIn (NumIns[i]),
      .Policy(Policies[i])
    ) i_equiv (
      .clk_i (clk),
      .rst_ni(rst_n),
      .done_o(done_equiv[i])
    );
  end

  initial begin
    wait (&{done_mux, done_tree, done_equiv});
    $display("PASS: all sizes, policies and implementations");
    $finish;
  end
endmodule
