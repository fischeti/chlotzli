// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Types of the technology cells that each technology defines for itself: the settings its SRAM
// macros take and the status they report, such as read and write margins, sleep and retention
// modes, power-up, or repair and self-test results. The cells pass them on without looking
// inside, so the cells above them stay the same for every technology.
//
// A technology replaces this package through the same astli override as its cells, with fields of
// its own. This one holds one placeholder bit each, which the behaviour ignores or keeps low.

package chl_tech_pkg;

  /// Settings of a `chl_tech_sram_*`: every macro it is built from gets the same.
  typedef struct packed {
    /// Placeholder; ignored.
    logic unused;
  } sram_cfg_t;

  /// Status of a `chl_tech_sram_*`, combined over the macros it is built from.
  typedef struct packed {
    /// Placeholder; always low.
    logic unused;
  } sram_status_t;

  /// Settings that work without anything chosen, to tie `cfg_i` to.
  localparam sram_cfg_t SramCfgDefault = '0;

endpackage
