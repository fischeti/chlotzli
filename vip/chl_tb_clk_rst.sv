// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench clock and reset: a free-running clock and an active-low reset that holds for its
// first cycles. For simulation only.
//
// `clk_o` starts low, waits `Offset`, and then toggles every `HalfPeriod`, so its first rising edge
// is at `Offset + HalfPeriod`. An offset keeps the edges of two clocks apart. Both are in
// nanoseconds, whatever the time unit where they are set: the module has its own, 1 ns with a
// precision of 1 ps, and a parameter carries only the number. `rst_no`
// starts low and rises at the falling edge after `ResetCycles` rising edges, half a cycle away
// from any edge where a flop samples it. Leave `rst_no` open for a test that drives its own reset.
//
// With `MaxCycles` above 0, the simulation stops with a fatal error once the clock has run that
// many cycles, so a test that hangs fails instead of running on.

module chl_tb_clk_rst #(
  /// Nanoseconds between two edges of `clk_o`.
  parameter realtime     HalfPeriod  = 5.0,
  /// Nanoseconds before `clk_o` starts toggling.
  parameter realtime     Offset      = 0.0,
  /// Rising edges of `clk_o` before `rst_no` rises.
  parameter int unsigned ResetCycles = 2,
  /// Cycles after which the simulation fails, or 0 for no limit.
  parameter int unsigned MaxCycles   = 0
) (
  output logic clk_o,
  output logic rst_no
);
  timeunit 1ns;
  timeprecision 1ps;

  initial begin
    clk_o = 1'b0;
    #(Offset);
    forever #(HalfPeriod) clk_o = ~clk_o;
  end

  initial begin
    rst_no = 1'b0;
    repeat (ResetCycles) @(posedge clk_o);
    @(negedge clk_o);
    rst_no = 1'b1;
  end

  if (MaxCycles != 0) begin : gen_timeout
    initial begin
      repeat (MaxCycles) @(posedge clk_o);
      $fatal(1, "still running after %0d cycles", MaxCycles);
    end
  end
endmodule
