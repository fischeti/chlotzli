// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Shared types and functions for the chlotzli cells.

package chlotzli_pkg;

  /// Width of an index into `n` items; at least 1, so a single item still gets a signal.
  function automatic int unsigned idx_width(int unsigned n);
    return (n > 1) ? $clog2(n) : 1;
  endfunction

endpackage
