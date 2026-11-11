// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Finds the first bit of `in_i` that equals `Value` (a one by default), searching from the LSB or
// the MSB, and returns its position: `in_i[idx_o]` is that bit whenever `found_o` is high.
// `idx_o` is meaningless while `found_o` is low.
//
// With `Value = FindOne`, a leading-zero count is `Width - 1 - idx_o` with `Dir = FindFromMsb`,
// and a trailing-zero count is `idx_o` with `FindFromLsb`; `FindZero` gives the counts of leading
// and trailing ones the same way. While `found_o` is low the count is `Width`, which `idx_o` does
// not give.
//
// A binary tree of depth `$clog2(Width)`: each node passes on the position from the child that
// wins in direction `Dir`, so the delay grows with the logarithm of the width.

`include "chlotzli/assertions.svh"

module chl_find_first #(
  parameter int unsigned          Width,
  parameter chl_pkg::find_dir_e   Dir   = chl_pkg::FindFromLsb,
  parameter chl_pkg::find_value_e Value = chl_pkg::FindOne
) (
  input  logic [Width-1:0] in_i,
  /// Some bit of `in_i` equals `Value`.
  output logic             found_o,
  /// Position of the first bit that equals `Value`.
  output logic [chl_pkg::idx_width(Width)-1:0] idx_o
);
  localparam int unsigned IdxWidth  = chl_pkg::idx_width(Width);
  // The tree is padded to a power of two; the padding bits never match, so they never win.
  localparam int unsigned NumLeaves = 2 ** IdxWidth;

  `CHL_STATIC_ASSERT(width, Width >= 1, "Width must be at least 1")

  // The bits that equal `Value`; the tree searches these for a one.
  logic [Width-1:0] match;
  assign match = (Value == chl_pkg::FindZero) ? ~in_i : in_i;

  // Level `k` has `NumLeaves >> k` nodes; level `IdxWidth` is the root.
  for (genvar k = 0; k <= IdxWidth; k++) begin : gen_level
    logic [(NumLeaves>>k)-1:0] found;
    logic [(NumLeaves>>k)-1:0][IdxWidth-1:0] idx;

    if (k == 0) begin : gen_leaves
      assign found = NumLeaves'(match);
      for (genvar n = 0; n < NumLeaves; n++) begin : gen_leaf
        assign idx[n] = IdxWidth'(n);
      end
    end else begin : gen_nodes
      for (genvar n = 0; n < (NumLeaves >> k); n++) begin : gen_node
        logic lo_found, hi_found, take_hi;

        assign lo_found = gen_level[k-1].found[2*n];
        assign hi_found = gen_level[k-1].found[2*n+1];
        // Searching from the LSB, the high child wins only when the low one is empty.
        assign take_hi  = (Dir == chl_pkg::FindFromMsb) ? hi_found : !lo_found;
        assign found[n] = lo_found || hi_found;
        assign idx[n]   = take_hi ? gen_level[k-1].idx[2*n+1] : gen_level[k-1].idx[2*n];
      end
    end
  end

  assign found_o = gen_level[IdxWidth].found[0];
  assign idx_o   = gen_level[IdxWidth].idx[0];
endmodule
