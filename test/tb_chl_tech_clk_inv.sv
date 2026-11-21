// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_tech_clk_inv` on a free-running clock. `clk_o` must be `clk_i` inverted after every edge,
// in both phases. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_tech_clk_inv;
  parameter int unsigned NumCycles = 100;

  logic clk, clk_out;

  chl_tb_clk_rst i_clk_rst (
    .clk_o (clk),
    .rst_no()
  );

  chl_tech_clk_inv i_dut (
    .clk_i(clk),
    .clk_o(clk_out)
  );

  initial begin
    repeat (2 * NumCycles) begin
      @(clk);
      #1;
      if (clk_out != (~clk)) begin
        $fatal(1, "clk_o %0b at %0t with clk_i %0b, expected it inverted", clk_out, $time, clk);
      end
    end
    $finish;
  end
endmodule
