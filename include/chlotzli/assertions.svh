// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Assertion macros.
//
// `CHL_STATIC_ASSERT` belongs in the cells: it checks parameters, in synthesis too. The run-time
// checks (`CHL_ASSERT`, `CHL_ASSERT_STREAM`) belong in the checker modules under `checks/`, which
// are bound into the cells and come only with the package's `checks` feature, never in the RTL.

`ifndef CHLOTZLI_ASSERTIONS_SVH
`define CHLOTZLI_ASSERTIONS_SVH

// Elaboration-time assertion: stops elaboration with `__msg` unless `__cond` holds. `__cond` must
// be a constant expression, such as a check of parameters. Use it in a module body, where a
// generate block may go; `__name` names that block `gen_assert_<__name>`, so it must be unique in
// the module. The message repeats the condition; tools add the file, line and instance.
`define CHL_STATIC_ASSERT(__name, __cond, __msg)     \
  if (!(__cond)) begin : gen_assert_``__name         \
    $fatal(1, "%s [failed: %s]", __msg, `"__cond`"); \
  end

// Run-time assertion: reports `__msg` as an error at every rising edge of `__clk` where the
// property `__prop` fails, except while `__rst_n` is low. `__prop` may use sequences and
// implications, such as `a |=> b`. Use it in a checker module; `__name` names the assertion
// `assert_<__name>`, so it must be unique in its scope.
`define CHL_ASSERT(__name, __prop, __msg, __clk = clk_i, __rst_n = rst_ni)                 \
  assert_``__name : assert property (@(posedge (__clk)) disable iff (!(__rst_n)) (__prop)) \
  else $error("%s", __msg);

// Checks the valid/ready rule on a stream that comes into a cell, from the cell's checker module:
// once `__valid` is high, it and `__data` must hold until `__ready` takes the item. Pass `1'b0` as
// `__data` for a stream without data in the cell. `__data` may be of any type, packed or not: it is compared as bits.
// The macro declares signals `chl_assert_<__name>_*` that keep the last cycle's item and whether it
// waited; it compares with those rather than with `$past`, which some simulators get wrong inside
// generate loops.
`define CHL_ASSERT_STREAM(__name, __valid, __ready, __data, __clk = clk_i, __rst_n = rst_ni) \
  logic [$bits(__data)-1:0] chl_assert_``__name``_bits, chl_assert_``__name``_bits_q;        \
  logic chl_assert_``__name``_waited_q;                                                      \
  assign chl_assert_``__name``_bits = {>>{__data}};                                          \
  always_ff @(posedge (__clk)) begin                                                         \
    chl_assert_``__name``_bits_q   <= chl_assert_``__name``_bits;                            \
    chl_assert_``__name``_waited_q <= (__valid) && !(__ready);                               \
  end                                                                                        \
  `CHL_ASSERT(__name``_valid_held, chl_assert_``__name``_waited_q |-> (__valid),             \
              `"__name: valid dropped before the item was taken`", __clk, __rst_n)           \
  `CHL_ASSERT(__name``_data_held,                                                            \
              chl_assert_``__name``_waited_q |->                                             \
                  (chl_assert_``__name``_bits == chl_assert_``__name``_bits_q),              \
              `"__name: the item changed before it was taken`", __clk, __rst_n)

`endif // CHLOTZLI_ASSERTIONS_SVH
