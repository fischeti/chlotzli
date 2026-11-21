// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench sink for a valid/ready stream: random back-pressure, and a count of the items taken.
// For simulation only.
//
// At every falling edge of `clk_i`, `ready_o` goes high with a chance of `ready_percent_i` in 100,
// read at that edge; 100 takes every item, 0 none. `count_o` is the number of items taken before
// the current rising edge, out of reset: it moves with the edge that takes an item, as a register
// would, so any process reads the same value at that edge.
//
// The sink checks nothing. To check that the stream keeps to the valid/ready rule, put
// `CHL_ASSERT_STREAM` from `chlotzli/assertions.svh` next to it.

module chl_tb_stream_sink (
  input  logic        clk_i,
  input  logic        rst_ni,
  /// Chance in 100 of being ready in a cycle.
  input  int unsigned ready_percent_i,
  input  logic        valid_i,
  output logic        ready_o,
  /// Items taken so far.
  output int unsigned count_o
);
  timeunit 1ns;
  timeprecision 1ps;

  initial begin
    count_o = 0;
    ready_o = 1'b0;
    forever begin
      @(posedge clk_i);
      if (rst_ni && valid_i && ready_o) count_o <= count_o + 1;
      @(negedge clk_i);
      ready_o = ($urandom_range(99) < ready_percent_i);
    end
  end
endmodule
