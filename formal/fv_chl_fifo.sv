// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Proof harness for `chl_fifo`, for `just formal`: one FIFO against a model, a queue that shifts
// toward its head, under every sequence of inputs that keeps to the valid/ready rule, flushes and
// resets included. In every cycle out of reset, `ready_o`, `valid_o`, `count_o` and, while
// `valid_o` is high, `data_o` must be what the model gives. So no item is lost, duplicated,
// reordered or changed, and a waiting output holds unless flushed. The covers show a full FIFO, a
// push and pop in one cycle, and an item handed on while flushing.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module fv_chl_fifo #(
  parameter int unsigned Depth     = 3,
  parameter int unsigned DataWidth = 4
) (
  input logic clk_i,
  input logic rst_ni,
  input logic flush_i,
  input logic valid_i,
  input logic [DataWidth-1:0] data_i,
  input logic ready_i
);
  localparam int unsigned CountWidth = chl_pkg::count_width(Depth);

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [CountWidth-1:0] count_t;

  logic   ready, valid;
  data_t  data;
  count_t count;

  chl_fifo #(
    .data_t(data_t),
    .Depth (Depth)
  ) i_fifo (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .flush_i(flush_i),
    .valid_i(valid_i),
    .ready_o(ready),
    .data_i (data_i),
    .valid_o(valid),
    .ready_i(ready_i),
    .data_o (data),
    .count_o(count)
  );

  // Every trace starts in reset; `start_q` marks its first cycle. A proof takes the initial value
  // as the state the trace starts in, which only this register needs.
  (* astli_allow = "variable-initializer" *) logic start_q = 1'b1;
  always_ff @(posedge clk_i) start_q <= 1'b0;
  `CHL_ASSUME(reset_first, !start_q || !rst_ni, "the trace does not start in reset", clk_i, 1'b1)
  `CHL_ASSUME_STREAM(in, valid_i, ready, data_i)

  // The model: item 0 is the head.
  data_t [Depth-1:0] model_q, model_d, shifted;
  count_t            model_count_q, model_count_d;
  logic push, pop;

  assign push = valid_i && ready;
  assign pop  = valid && ready_i;

  always_comb begin
    shifted = model_q;
    if (pop) shifted = model_q >> DataWidth;
    model_count_d = model_count_q + count_t'(push) - count_t'(pop);
    model_d       = shifted;
    if (push) model_d[model_count_q-count_t'(pop)] = data_i;
    if (flush_i) model_count_d = '0;
  end

  `CHL_FF(model_q, model_d, '0)
  `CHL_FF(model_count_q, model_count_d, '0)

  `CHL_ASSERT(count, count == model_count_q, "count_o differs from the model")
  `CHL_ASSERT(ready, ready == (!flush_i && (model_count_q != count_t'(Depth))),
              "ready_o differs from the model")
  `CHL_ASSERT(valid, valid == (model_count_q != '0), "valid_o differs from the model")
  `CHL_ASSERT(data, !valid || (data == model_q[0]), "data_o differs from the model's head")

  `CHL_COVER(full, count == count_t'(Depth))
  `CHL_COVER(push_and_pop, push && pop)
  `CHL_COVER(pop_while_flushing, pop && flush_i)
endmodule
