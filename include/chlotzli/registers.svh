// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Flip-flop macros. All flops reset asynchronously on the active-low `rst_ni` unless noted.

`ifndef CHLOTZLI_REGISTERS_SVH
`define CHLOTZLI_REGISTERS_SVH

// Flop with asynchronous active-low reset to `__reset_value`.
`define CHL_FF(__q, __d, __reset_value, __clk = clk_i, __arst_n = rst_ni) \
  always_ff @(posedge (__clk) or negedge (__arst_n)) begin                \
    if (!(__arst_n)) begin                                                \
      __q <= (__reset_value);                                             \
    end else begin                                                        \
      __q <= (__d);                                                       \
    end                                                                   \
  end

// Flop with load enable and asynchronous active-low reset to `__reset_value`.
`define CHL_FFL(__q, __d, __load, __reset_value, __clk = clk_i, __arst_n = rst_ni) \
  always_ff @(posedge (__clk) or negedge (__arst_n)) begin                         \
    if (!(__arst_n)) begin                                                         \
      __q <= (__reset_value);                                                      \
    end else if (__load) begin                                                     \
      __q <= (__d);                                                                \
    end                                                                            \
  end

// Flop with load enable and no reset.
`define CHL_FFLNR(__q, __d, __load, __clk = clk_i) \
  always_ff @(posedge (__clk)) begin               \
    if (__load) begin                              \
      __q <= (__d);                                \
    end                                            \
  end

`endif // CHLOTZLI_REGISTERS_SVH
