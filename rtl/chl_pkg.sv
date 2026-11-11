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
    /// The lowest matching bit wins.
    FindFromLsb,
    /// The highest matching bit wins.
    FindFromMsb
  } find_dir_e;

  /// Bit value that `chl_find_first` searches for.
  typedef enum logic {
    /// Find a set bit.
    FindOne,
    /// Find a clear bit.
    FindZero
  } find_value_e;

  /// Policy of `chl_arbiter`.
  typedef enum logic {
    /// The lowest-indexed request wins.
    ArbFixed,
    /// The first request above the last accepted winner wins, wrapping around, so every request is
    /// granted within `NumReq` accepted grants.
    ArbRoundRobin
  } arb_policy_e;

  /// Implementation of `chl_stream_arbiter`. Both make the same choices and hold the same state.
  typedef enum logic {
    /// A `chl_arbiter` picks the input, then a `NumIn`:1 mux on its index selects the data, so the
    /// data path starts only once the whole choice is made.
    StreamArbMux,
    /// The data passes through the choice tree itself: every node's choice selects its data at
    /// once, so `data_o` settles about when `idx_o` does.
    StreamArbTree
  } stream_arb_impl_e;

endpackage
