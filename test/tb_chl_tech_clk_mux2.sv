// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_tech_clk_mux2` between two free-running clocks of different periods, with `sel_i`
// changing at random. `clk_o` must be the clock `sel_i` picks, checked away from the edges of
// either clock. Passes after `NumSteps` steps.

(* astli_test *)
module tb_chl_tech_clk_mux2;
  parameter int unsigned NumSteps = 5000;

  // The clocks change on even times only, `sel` and the checks on odd times.
  logic clk0, clk1, sel, clk_muxed;

  chl_tb_clk_rst #(
    .HalfPeriod(10)
  ) i_clk0 (
    .clk_o (clk0),
    .rst_no()
  );

  chl_tb_clk_rst #(
    .HalfPeriod(14)
  ) i_clk1 (
    .clk_o (clk1),
    .rst_no()
  );

  chl_tech_clk_mux2 i_dut (
    .clk0_i(clk0),
    .clk1_i(clk1),
    .sel_i (sel),
    .clk_o (clk_muxed)
  );

  initial begin
    sel = 1'b0;
    repeat (NumSteps) begin
      #1;
      if ($urandom_range(3) == 0) sel = ~sel;
      #2;
      if (clk_muxed != (sel ? clk1 : clk0)) begin
        $fatal(1, "clk_o %0b at %0t with sel_i %0b, clk0_i %0b, clk1_i %0b", clk_muxed, $time, sel,
               clk0, clk1);
      end
      #1;
    end
    $finish;
  end
endmodule
