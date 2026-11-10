// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_cut`: runs one random-stall bench per implementation, in parallel.

module tb_chl_cut;
  logic clk, rst_n;
  logic done_bypass, done_elastic, done_skid;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end

  chl_cut_bench #(
    .Impl(chl_pkg::CutBypass)
  ) i_bypass (
    .clk_i (clk),
    .rst_ni(rst_n),
    .done_o(done_bypass)
  );

  chl_cut_bench #(
    .Impl(chl_pkg::CutElastic)
  ) i_elastic (
    .clk_i (clk),
    .rst_ni(rst_n),
    .done_o(done_elastic)
  );

  chl_cut_bench #(
    .Impl(chl_pkg::CutSkid)
  ) i_skid (
    .clk_i (clk),
    .rst_ni(rst_n),
    .done_o(done_skid)
  );

  initial begin
    wait (done_bypass && done_elastic && done_skid);
    $display("PASS: all implementations");
    $finish;
  end
endmodule
