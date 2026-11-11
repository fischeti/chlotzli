// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Assertion macros.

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

`endif // CHLOTZLI_ASSERTIONS_SVH
