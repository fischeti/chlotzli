// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Position of the set bit of a one-hot `in_i`: `in_i[idx_o]` is set whenever exactly one bit is.
// Zero gives position 0, like `in_i[0]` set; tell them apart with `|in_i` where both can occur.
//
// Bit `j` of `idx_o` is the OR of every bit of `in_i` whose position has bit `j` set: one OR tree
// per bit of the position, with no priority between the bits. So it is smaller and faster than
// `chl_find_first`, which gives the same position for a one-hot input, but it relies on there
// being only one set bit: with several, `idx_o` is the bitwise OR of their positions. Where the
// input may have several, use `chl_find_first`.

`include "chlotzli/assertions.svh"

module chl_onehot_to_bin #(
  parameter int unsigned Width
) (
  /// One-hot, or zero.
  input  logic [Width-1:0] in_i,
  /// Position of the set bit.
  output logic [chl_pkg::idx_width(Width)-1:0] idx_o
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(Width);

  `CHL_STATIC_ASSERT(width, Width >= 1, "Width must be at least 1")

  // The positions that have bit `j` set.
  function automatic logic [Width-1:0] positions_with_bit(int unsigned j);
    logic [Width-1:0] mask;
    for (int unsigned i = 0; i < Width; i++) mask[i] = ((i >> j) & 1) != 0;
    return mask;
  endfunction

  // A parameter, so that the mask is worked out once, at elaboration; a call in the `assign` would
  // run again whenever `in_i` changes in some simulators.
  for (genvar j = 0; j < IdxWidth; j++) begin : gen_bit
    localparam logic [Width-1:0] Positions = positions_with_bit(j);

    assign idx_o[j] = |(in_i & Positions);
  end
endmodule
