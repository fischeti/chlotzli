// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench scoreboard for streams that keep order per input: watches `NumIn` valid/ready streams
// into a design and `NumOut` out of it, and checks that every item that comes out is the oldest
// item taken from its input and not yet out. For simulation only.
//
// At every rising edge of `clk_i` out of reset, the scoreboard queues the item of every input
// handshake, then checks the item of every output handshake against the head of the queue of the
// input `out_idx_i` names, and drops it. So an item may go in and out at the same edge, through a
// design with a combinational path. The simulation stops with a fatal error when an item comes out
// that differs from that head, or from an input that has nothing queued. Reset drops every queue.
//
// Items are compared as `data_t`: numbered or random items both work. Each item comes out once, at
// one output; a design that copies items, such as a fork, needs a scoreboard per output.
// `count_o` is the number of items queued before the current rising edge, so a test is done once
// every item went in and `count_o` is back at 0; items that never come out are for the test to
// catch, by such a check or a time limit.

module chl_tb_stream_scoreboard #(
  parameter type         data_t,
  parameter int unsigned NumIn    = 1,
  parameter int unsigned NumOut   = 1,
  /// Width of `out_idx_i`.
  parameter int unsigned IdxWidth = chl_pkg::idx_width(NumIn)
) (
  input  logic             clk_i,
  input  logic             rst_ni,
  input  logic [NumIn-1:0] in_valid_i,
  input  logic [NumIn-1:0] in_ready_i,
  input  data_t [NumIn-1:0]  in_data_i,
  input  logic [NumOut-1:0]  out_valid_i,
  input  logic [NumOut-1:0]  out_ready_i,
  input  data_t [NumOut-1:0] out_data_i,
  /// The input each output's item comes from; read only with more than one input.
  input  logic [NumOut-1:0][IdxWidth-1:0] out_idx_i,
  /// Items queued, over all inputs.
  output int unsigned count_o
);
  timeunit 1ns;
  timeprecision 1ps;

  // Items taken from each input and not yet out, oldest first.
  data_t queue[NumIn][$];

  initial begin
    int unsigned src, count;
    count_o = 0;
    forever begin
      @(posedge clk_i);
      if (!rst_ni) begin
        for (int unsigned i = 0; i < NumIn; i++) queue[i].delete();
      end else begin
        for (int unsigned i = 0; i < NumIn; i++) begin
          if (in_valid_i[i] && in_ready_i[i]) queue[i].push_back(in_data_i[i]);
        end
        for (int unsigned o = 0; o < NumOut; o++) begin
          if (out_valid_i[o] && out_ready_i[o]) begin
            src = (NumIn > 1) ? int'(out_idx_i[o]) : 0;
            if (src >= NumIn) begin
              $fatal(1, "output %0d took an item from input %0d, of %0d inputs", o, src, NumIn);
            end else if (queue[src].size() == 0) begin
              $fatal(1, "output %0d took %p from input %0d, which has nothing queued", o,
                     out_data_i[o], src);
            end else if (out_data_i[o] != queue[src][0]) begin
              $fatal(1, "output %0d took %p from input %0d, expected %p", o, out_data_i[o], src,
                     queue[src][0]);
            end
            void'(queue[src].pop_front());
          end
        end
      end
      count = 0;
      for (int unsigned i = 0; i < NumIn; i++) count += queue[i].size();
      count_o <= count;
    end
  end
endmodule
