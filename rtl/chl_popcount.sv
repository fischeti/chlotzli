// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Counts the set bits of `in_i`, from 0 to `Width`. For the clear bits, count `~in_i`, or take the
// count from `Width`.
//
// A binary tree of adders, `$clog2(Width)` levels deep: the leaves are the bits, and each node adds
// its children's counts with an adder one bit wider than theirs, so the delay grows with the
// logarithm of the width and each adder is no wider than it must be.

`include "chlotzli/assertions.svh"

module chl_popcount #(
  parameter int unsigned Width
) (
  input  logic [Width-1:0] in_i,
  /// Number of set bits.
  output logic [chl_pkg::count_width(Width)-1:0] count_o
);
  localparam int unsigned Depth      = chl_pkg::idx_width(Width);
  localparam int unsigned CountWidth = chl_pkg::count_width(Width);
  // The tree is padded to a power of two with clear bits, which count nothing.
  localparam int unsigned NumLeaves  = 2 ** Depth;

  `CHL_STATIC_ASSERT(width, Width >= 1, "Width must be at least 1")

  // Level `k` has `NumLeaves >> k` nodes, each counting up to `2^k` bits in `k + 1` bits; level
  // `Depth` is the root.
  for (genvar k = 0; k <= Depth; k++) begin : gen_level
    logic [(NumLeaves>>k)-1:0][k:0] count;

    if (k == 0) begin : gen_leaves
      assign count = NumLeaves'(in_i);
    end else begin : gen_nodes
      for (genvar n = 0; n < (NumLeaves >> k); n++) begin : gen_node
        assign count[n] = (k + 1)'(gen_level[k-1].count[2*n]) +
                          (k + 1)'(gen_level[k-1].count[2*n+1]);
      end
    end
  end

  // The root may be wider than the count needs; the count never exceeds `Width`.
  assign count_o = CountWidth'(gen_level[Depth].count[0]);
endmodule
