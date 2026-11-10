// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Finds the first set bit of `in_i`, searching from the LSB or the MSB, and returns its position:
// `in_i[idx_o]` is that bit whenever `found_o` is high. For a leading-zero count, take
// `Width - 1 - idx_o` with `Dir = FindFromMsb`; for a trailing-zero count, `idx_o` with
// `FindFromLsb`. `idx_o` is meaningless while `found_o` is low.
//
// A binary tree of depth `$clog2(Width)`: each node passes on the position from the child that
// wins in direction `Dir`, so the delay grows with the logarithm of the width.

module chl_find_first #(
  parameter int unsigned        Width,
  parameter chl_pkg::find_dir_e Dir = chl_pkg::FindFromLsb
) (
  input  logic [Width-1:0] in_i,
  /// Some bit of `in_i` is set.
  output logic             found_o,
  /// Position of the first set bit.
  output logic [chl_pkg::idx_width(Width)-1:0] idx_o
);
  localparam int unsigned IdxWidth  = chl_pkg::idx_width(Width);
  // The tree is padded to a power of two; the padding bits are zero, so they never win.
  localparam int unsigned NumLeaves = 2 ** IdxWidth;

  if (Width == 0) begin : gen_invalid
    $fatal(1, "chl_find_first: Width must be at least 1");
  end

  // Level `k` has `NumLeaves >> k` nodes; level `IdxWidth` is the root.
  for (genvar k = 0; k <= IdxWidth; k++) begin : gen_level
    logic [(NumLeaves>>k)-1:0] found;
    logic [(NumLeaves>>k)-1:0][IdxWidth-1:0] idx;

    if (k == 0) begin : gen_leaves
      assign found = NumLeaves'(in_i);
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
