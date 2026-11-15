// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_rob`, bound into every instance: every write goes to a slot below
// `Depth` that is allocated and not yet written, at the earliest in the cycle it is allocated, and
// no two ports write one slot in a cycle. The checks keep their own record of those slots, from
// the ports alone.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_rob_checks #(
  parameter int unsigned Depth,
  parameter int unsigned NumWr
) (
  input logic clk_i,
  input logic rst_ni,
  input logic alloc_valid_i,
  /// The cell's `alloc_ready_o`.
  input logic alloc_ready_i,
  /// The cell's `alloc_idx_o`.
  input logic [chl_pkg::idx_width(Depth)-1:0] alloc_idx_i,
  input logic [NumWr-1:0] wr_valid_i,
  input logic [NumWr-1:0][chl_pkg::idx_width(Depth)-1:0] wr_idx_i
);
  // `waiting_q[i]`: slot `i` is allocated and waits for its write; `waiting` counts one being
  // allocated now.
  logic [Depth-1:0] waiting_q, waiting_d, waiting, written;

  always_comb begin
    waiting = waiting_q;
    if (alloc_valid_i && alloc_ready_i) waiting[alloc_idx_i] = 1'b1;
    written = '0;
    for (int unsigned p = 0; p < NumWr; p++) begin
      if (wr_valid_i[p] && (int'(wr_idx_i[p]) < int'(Depth))) written[wr_idx_i[p]] = 1'b1;
    end
  end

  assign waiting_d = waiting & ~written;

  `CHL_FF(waiting_q, waiting_d, '0)

  for (genvar p = 0; p < NumWr; p++) begin : gen_port
    `CHL_ASSERT(idx_in_range, wr_valid_i[p] |-> (int'(wr_idx_i[p]) < int'(Depth)),
                "write to a slot of Depth or more")
    `CHL_ASSERT(slot_waiting,
                (wr_valid_i[p] && (int'(wr_idx_i[p]) < int'(Depth))) |-> waiting[wr_idx_i[p]],
                "write to a slot that is free or already written")
    for (genvar q = p + 1; q < NumWr; q++) begin : gen_other
      `CHL_ASSERT(one_writer, !(wr_valid_i[p] && wr_valid_i[q] && (wr_idx_i[p] == wr_idx_i[q])),
                  "two ports write one slot in a cycle")
    end
  end
endmodule

bind chl_rob chl_rob_checks #(
  .Depth(Depth),
  .NumWr(NumWr)
) i_checks (
  .clk_i        (clk_i),
  .rst_ni       (rst_ni),
  .alloc_valid_i(alloc_valid_i),
  .alloc_ready_i(alloc_ready_o),
  .alloc_idx_i  (alloc_idx_o),
  .wr_valid_i   (wr_valid_i),
  .wr_idx_i     (wr_idx_i)
);
