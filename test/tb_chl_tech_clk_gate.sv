// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_tech_clk_gate` with `en_i` and `test_en_i` changing at random times in both phases of
// the clock, never on an edge. Every high phase of `clk_i` must pass whole when either enable was
// high at its rising edge, and not at all otherwise; `clk_o` may change only together with `clk_i`,
// so an enable that changes in the high phase cuts nothing short. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_tech_clk_gate;
  parameter int unsigned NumCycles = 2000;

  // Edges of `clk` fall on multiples of `HalfPeriod`; the enables change between them.
  localparam int unsigned HalfPeriod = 5;

  logic clk, done;

  chl_tb_clk_rst #(
    .HalfPeriod(HalfPeriod)
  ) i_clk_rst (
    .clk_o (clk),
    .rst_no()
  );

  logic en, test_en, clk_gated;

  chl_tech_clk_gate i_dut (
    .clk_i    (clk),
    .en_i     (en),
    .test_en_i(test_en),
    .clk_o    (clk_gated)
  );

  // Enables: once per half period, at a random time between its edges. `en` changes half the
  // time, `test_en` now and then.
  initial begin
    en      = 1'b0;
    test_en = 1'b0;
    for (int unsigned n = 0; n < 2 * NumCycles; n++) begin
      // Steps of #1, which Verilator knows to be nonzero, unlike a computed delay.
      repeat ($urandom_range(HalfPeriod - 1, 1)) #1;
      if ($urandom_range(1) == 0) en = ~en;
      if ($urandom_range(15) == 0) test_en = ~test_en;
      @(clk);
    end
  end

  // No glitch: `clk_o` changes only on an edge of `clk_i`, and to its value.
  always @(clk_gated) begin
    if ((($time % HalfPeriod) != 0) || (clk_gated != clk)) begin
      $fatal(1, "clk_o went to %0b at %0t, with clk_i %0b", clk_gated, $time, clk);
    end
  end

  // Every high phase passes whole if an enable was high at its rising edge, and low phases stay low.
  initial begin
    logic enabled;
    done = 1'b0;
    repeat (NumCycles - 1) begin
      @(posedge clk);
      enabled = en | test_en;
      #1;
      if (clk_gated != enabled) begin
        $fatal(1, "clk_o %0b in the high phase at %0t, expected %0b", clk_gated, $time, enabled);
      end
      #(HalfPeriod);
      if (clk_gated != 1'b0) begin
        $fatal(1, "clk_o %0b in the low phase at %0t, expected 0", clk_gated, $time);
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
