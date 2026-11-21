// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Flip-flop macros, for every flop of the package.
//
// Flops reset on the active-low `rst_ni`, asynchronously by default: the reset takes effect at
// once, without a clock. Define `CHL_SYNC_RESET` to make `CHL_FF` and `CHL_FFL` reset
// synchronously instead, at a rising clock edge while `rst_ni` is low, so the clock must run during
// reset. The define applies to the whole compilation, so every cell of the package resets the same
// way. `CHL_FF_ARST` resets asynchronously either way, for the few flops whose job needs it.

`ifndef CHLOTZLI_REGISTERS_SVH
`define CHLOTZLI_REGISTERS_SVH

// The event a resettable flop waits for: the clock's rising edge, and the reset's falling edge
// unless `CHL_SYNC_RESET` is defined.
`ifdef CHL_SYNC_RESET
`define CHL_FF_EVENT_(__clk, __rst_n) @(posedge (__clk))
`else
`define CHL_FF_EVENT_(__clk, __rst_n) @(posedge (__clk) or negedge (__rst_n))
`endif // CHL_SYNC_RESET

// Flop with active-low reset to `__reset_value`.
`define CHL_FF(__q, __d, __reset_value, __clk = clk_i, __rst_n = rst_ni) \
  always_ff `CHL_FF_EVENT_(__clk, __rst_n) begin                         \
    if (!(__rst_n)) begin                                                \
      __q <= (__reset_value);                                            \
    end else begin                                                       \
      __q <= (__d);                                                      \
    end                                                                  \
  end

// Flop with load enable and active-low reset to `__reset_value`.
`define CHL_FFL(__q, __d, __load, __reset_value, __clk = clk_i, __rst_n = rst_ni) \
  always_ff `CHL_FF_EVENT_(__clk, __rst_n) begin                                  \
    if (!(__rst_n)) begin                                                         \
      __q <= (__reset_value);                                                     \
    end else if (__load) begin                                                    \
      __q <= (__d);                                                               \
    end                                                                           \
  end

// Flop with asynchronous active-low reset to `__reset_value`, whatever `CHL_SYNC_RESET` says: for
// a flop that must reset without a clock, such as a reset synchronizer's.
`define CHL_FF_ARST(__q, __d, __reset_value, __clk = clk_i, __arst_n = rst_ni) \
  always_ff @(posedge (__clk) or negedge (__arst_n)) begin                     \
    if (!(__arst_n)) begin                                                     \
      __q <= (__reset_value);                                                  \
    end else begin                                                             \
      __q <= (__d);                                                            \
    end                                                                        \
  end

// Flop with load enable and no reset.
`define CHL_FFLNR(__q, __d, __load, __clk = clk_i) \
  always_ff @(posedge (__clk)) begin               \
    if (__load) begin                              \
      __q <= (__d);                                \
    end                                            \
  end

`endif // CHLOTZLI_REGISTERS_SVH
