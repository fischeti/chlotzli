// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Shared types and functions for the chlotzli cells.

package chl_pkg;

  /// Width of an index into `n` items; at least 1, so a single item still gets a signal.
  function automatic int unsigned idx_width(int unsigned n);
    return (n > 1) ? $clog2(n) : 1;
  endfunction

  /// Width of a count from 0 to `n` inclusive; at least 1.
  function automatic int unsigned count_width(int unsigned n);
    return idx_width(n + 1);
  endfunction

  /// Implementation of `chl_cut`.
  typedef enum logic [1:0] {
    /// Plain wires: no register, no latency.
    CutBypass,
    /// Two-entry ring buffer. Every item is written once and never moved; `data_o` comes from a
    /// 2:1 mux on the read pointer.
    CutElastic,
    /// Output register plus a skid register. `data_o` comes straight from a flop; an item that
    /// arrives as the output stalls waits in the skid register and is copied over afterwards.
    CutSkid
  } cut_impl_e;

  /// Search direction of `chl_find_first`.
  typedef enum logic {
    /// The lowest set bit wins.
    FindFromLsb,
    /// The highest set bit wins.
    FindFromMsb
  } find_dir_e;

endpackage
