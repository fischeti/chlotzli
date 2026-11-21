// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench source for a valid/ready stream: offers `NumItems` items, with random gaps, and keeps
// to the valid/ready rule, so once `valid_o` is high it and `data_o` hold until `ready_i` takes the
// item. For simulation only.
//
// Out of reset, the source samples the handshake at every rising edge of `clk_i` and drives at the
// falling edge after it: whenever it offers nothing or its item was just taken, it offers the next
// one with a chance of `valid_percent_i` in 100, and takes `data_i` as that item. So `data_i` must
// be settled by the falling edge: drive it from `count_o`, as in `data_t'(count_o)` for numbered
// items, or from signals that change only at the rising edge, such as a register of `$urandom()`.
// `valid_percent_i` is read at the same falling edge; 100 sends at full rate.
//
// `count_o` is the number of items taken before the current rising edge: it moves with the edge
// that takes an item, as a register would, so any process reads the same value at that edge. The
// source is done once it reaches `NumItems`, and offers nothing after.

module chl_tb_stream_source #(
  parameter type         data_t,
  /// Items to send.
  parameter int unsigned NumItems
) (
  input  logic        clk_i,
  input  logic        rst_ni,
  /// Chance in 100 of offering an item in a cycle where one is due.
  input  int unsigned valid_percent_i,
  /// The next item, taken at the falling edge where the source offers it.
  input  data_t       data_i,
  output logic        valid_o,
  input  logic        ready_i,
  output data_t       data_o,
  /// Items taken so far.
  output int unsigned count_o
);
  timeunit 1ns;
  timeprecision 1ps;

  initial begin
    logic accepted;
    count_o = 0;
    valid_o = 1'b0;
    data_o  = '0;
    @(posedge rst_ni);
    while (count_o < NumItems) begin
      @(posedge clk_i);
      accepted = valid_o && ready_i;
      if (accepted) count_o <= count_o + 1;
      @(negedge clk_i);
      if (!valid_o || accepted) begin
        valid_o = (count_o < NumItems) && ($urandom_range(99) < valid_percent_i);
        data_o  = data_i;
      end
    end
  end
endmodule
