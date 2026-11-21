// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Assertion macros.
//
// `CHL_STATIC_ASSERT` belongs in the cells: it checks parameters, in synthesis too. The run-time
// checks (`CHL_ASSERT`, `CHL_ASSERT_STREAM`) belong in the checker modules under `checks/`, which
// are bound into the cells and come only with the package's `checks` feature, never in the RTL.
// The formal harnesses under `formal/` add `CHL_ASSUME`, `CHL_ASSUME_STREAM`,
// `CHL_ASSUME_RESET_FIRST` and `CHL_COVER`.
//
// Run-time properties are boolean expressions, checked at every rising clock edge: write an
// implication as `!(a) || (b)`, and compare with a registered copy rather than `$past`. The yosys
// frontend for the proofs takes nothing else.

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
// boolean `__prop` fails, except while `__rst_n` is low. Use it in a checker module; `__name`
// names the assertion `assert_<__name>`, so it must be unique in its scope.
`define CHL_ASSERT(__name, __prop, __msg, __clk = clk_i, __rst_n = rst_ni)                 \
  assert_``__name : assert property (@(posedge (__clk)) disable iff (!(__rst_n)) (__prop)) \
  else $error("%s", __msg);

// Run-time assumption, for a formal harness: as `CHL_ASSERT`, but the proof takes `__prop` as
// given instead of proving it; a simulation still reports it when it fails. Named
// `assume_<__name>`.
`define CHL_ASSUME(__name, __prop, __msg, __clk = clk_i, __rst_n = rst_ni)                 \
  assume_``__name : assume property (@(posedge (__clk)) disable iff (!(__rst_n)) (__prop)) \
  else $error("%s", __msg);

// Assumption for a formal harness: every trace starts in reset, so `__rst_n` is low in its first
// cycle; afterwards it may rise and fall at will. A proof takes a register's initial value as the
// state the trace starts in, and the register `chl_assume_reset_first_q` this declares is the only
// one that needs one: it marks the first cycle. Use it once per harness; the assumption is named
// `assume_reset_first`.
`define CHL_ASSUME_RESET_FIRST(__clk = clk_i, __rst_n = rst_ni)                     \
  (* astli_allow = "variable-initializer" *) logic chl_assume_reset_first_q = 1'b1; \
  always_ff @(posedge (__clk)) chl_assume_reset_first_q <= 1'b0;                    \
  `CHL_ASSUME(reset_first, !chl_assume_reset_first_q || !(__rst_n),                 \
              "the trace does not start in reset", __clk, 1'b1)

// Cover point, for a formal harness: the proof shows a trace in which the boolean `__prop` holds
// at a rising edge of `__clk` out of reset, or fails if none exists. Named `cover_<__name>`.
`define CHL_COVER(__name, __prop, __clk = clk_i, __rst_n = rst_ni) \
  cover_``__name : cover property (@(posedge (__clk)) disable iff (!(__rst_n)) (__prop));

// The valid/ready rule on a stream, as `CHL_ASSERT_STREAM` and `CHL_ASSUME_STREAM` give it:
// `__kind` is `ASSERT` or `ASSUME`.
`define CHL_STREAM_RULE_(__kind, __name, __valid, __ready, __data, __clk, __rst_n)    \
  logic [$bits(__data)-1:0] chl_assert_``__name``_bits, chl_assert_``__name``_bits_q; \
  logic chl_assert_``__name``_waited, chl_assert_``__name``_waited_q;                 \
  assign chl_assert_``__name``_bits   = {>>{__data}};                                 \
  assign chl_assert_``__name``_waited = (__valid) && !(__ready);                      \
  always_ff @(posedge (__clk)) begin                                                  \
    chl_assert_``__name``_bits_q   <= chl_assert_``__name``_bits;                     \
    chl_assert_``__name``_waited_q <= chl_assert_``__name``_waited;                   \
  end                                                                                 \
  `CHL_``__kind(__name``_valid_held, !chl_assert_``__name``_waited_q || (__valid),    \
              `"__name: valid dropped before the item was taken`", __clk, __rst_n)    \
  `CHL_``__kind(__name``_data_held,                                                   \
              !chl_assert_``__name``_waited_q ||                                      \
                  (chl_assert_``__name``_bits == chl_assert_``__name``_bits_q),       \
              `"__name: the item changed before it was taken`", __clk, __rst_n)

// Checks the valid/ready rule on a stream that comes into a cell, from the cell's checker module:
// once `__valid` is high, it and `__data` must hold until `__ready` takes the item. Pass `1'b0` as
// `__data` for a stream without data in the cell. `__data` may be of any type, packed or not: it is
// compared as bits. The macro declares signals `chl_assert_<__name>_*` that keep the last cycle's
// item and whether it waited.
`define CHL_ASSERT_STREAM(__name, __valid, __ready, __data, __clk = clk_i, __rst_n = rst_ni) \
  `CHL_STREAM_RULE_(ASSERT, __name, __valid, __ready, __data, __clk, __rst_n)

// The same rule as an assumption, for a formal harness: the stream it drives into a cell keeps to
// it. As `CHL_ASSERT_STREAM` otherwise.
`define CHL_ASSUME_STREAM(__name, __valid, __ready, __data, __clk = clk_i, __rst_n = rst_ni) \
  `CHL_STREAM_RULE_(ASSUME, __name, __valid, __ready, __data, __clk, __rst_n)

`endif // CHLOTZLI_ASSERTIONS_SVH
