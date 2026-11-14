// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Makes a reset for the `clk_i` domain from an active-low reset that may come from anywhere.
// `rst_no` falls together with `rst_ni`, without waiting for a clock edge, so the domain resets
// even while its clock is stopped. It rises only at the `Stages`-th edge of `clk_i` after `rst_ni`
// rises, or one later if the release lands close to an edge. So every flop in the domain leaves
// reset on the same edge, and a release close to an edge cannot leave some of them in reset and
// others not.
//
// A `chl_sync` that shifts in a one: its asynchronous reset carries the assertion straight
// through, and its chain resolves the release. `Stages` follows the same rules as there, which is
// why it has no default.

module chl_rst_sync #(
  parameter int unsigned Stages
) (
  input  logic clk_i,
  /// Reset to synchronize, active low, from any domain.
  input  logic rst_ni,
  /// Reset for the `clk_i` domain, active low.
  output logic rst_no
);
  chl_sync #(
    .Stages    (Stages),
    .ResetValue(1'b0)
  ) i_sync (
    .clk_i (clk_i),
    .rst_ni(rst_ni),
    .d_i   (1'b1),
    .q_o   (rst_no)
  );
endmodule
