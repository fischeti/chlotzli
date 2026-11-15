// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Reorder buffer of `Depth` slots: hands out slots in order, takes their results in any order,
// and releases the results in the order of the slots. A requester allocates a slot with the
// `alloc` handshake and gets its index, `alloc_idx_o`, to send along with its request; whoever
// answers writes the result to that slot with `wr_valid_i`, `wr_idx_i` and `wr_data_i`, on any
// of `NumWr` ports. The output offers the result of the oldest slot once it is written, and
// frees the slot when `ready_i` takes it; a younger slot that is written waits behind it.
//
// A write has no `ready`: its slot is reserved, so it always lands. Each allocated slot takes
// exactly one write, at the earliest in the cycle it is allocated; the checks flag a write to a
// slot that is free or already written, and two ports writing one slot in a cycle.
//
// `alloc_ready_o`, `alloc_idx_o`, `valid_o` and `data_o` depend on the state alone, so there is no
// combinational path through the buffer. A result goes out from the cycle after it is written at
// the earliest, and a slot freed in one cycle is offered for allocation from the next. Allocation
// and release each run at one per cycle as long as `Depth` covers the cycles from allocating a slot
// to freeing it. Any `Depth` from 1 works, powers of two or not.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_rob #(
  parameter type         data_t,
  parameter int unsigned Depth,
  /// Write ports for results.
  parameter int unsigned NumWr = 1
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// Allocation handshake: takes the slot at `alloc_idx_o`.
  input  logic alloc_valid_i,
  output logic alloc_ready_o,
  output logic [chl_pkg::idx_width(Depth)-1:0] alloc_idx_o,
  /// Results, one per port and cycle, to the slots their indices name.
  input  logic [NumWr-1:0] wr_valid_i,
  input  logic [NumWr-1:0][chl_pkg::idx_width(Depth)-1:0] wr_idx_i,
  input  data_t [NumWr-1:0] wr_data_i,
  /// Output handshake: the results, in the order their slots were allocated.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o
);
  localparam int unsigned IdxWidth   = chl_pkg::idx_width(Depth);
  localparam int unsigned CountWidth = chl_pkg::count_width(Depth);

  typedef logic [IdxWidth-1:0] idx_t;
  typedef logic [CountWidth-1:0] count_t;

  `CHL_STATIC_ASSERT(depth, Depth >= 1, "Depth must be at least 1")
  `CHL_STATIC_ASSERT(num_wr, NumWr >= 1, "NumWr must be at least 1")

  // Next ring position, wrapping after `Depth - 1`.
  function automatic idx_t next_idx(idx_t idx);
    return (idx == idx_t'(Depth - 1)) ? '0 : idx + idx_t'(1);
  endfunction

  data_t            mem_q[Depth];
  data_t            mem_d[Depth];
  logic [Depth-1:0] mem_load;
  // `done_q[i]`: slot `i` holds its result, not yet released.
  logic [Depth-1:0] done_q, done_d, pop_slot;
  idx_t             tail_q, tail_d, head_q, head_d;
  count_t           count_q, count_d;
  logic             alloc, pop;

  assign alloc         = alloc_valid_i && alloc_ready_o;
  assign pop           = valid_o && ready_i;
  assign alloc_ready_o = (count_q != count_t'(Depth));
  assign alloc_idx_o   = tail_q;
  assign valid_o       = done_q[head_q];
  assign data_o        = mem_q[head_q];

  // Every slot loads from the port that writes it; the checks make sure only one does.
  always_comb begin
    for (int unsigned i = 0; i < Depth; i++) begin
      mem_load[i] = 1'b0;
      mem_d[i]    = mem_q[i];
      for (int unsigned p = 0; p < NumWr; p++) begin
        if (wr_valid_i[p] && (wr_idx_i[p] == idx_t'(i))) begin
          mem_load[i] = 1'b1;
          mem_d[i]    = wr_data_i[p];
        end
      end
      pop_slot[i] = pop && (head_q == idx_t'(i));
    end
  end

  assign done_d  = (done_q | mem_load) & ~pop_slot;
  assign tail_d  = alloc ? next_idx(tail_q) : tail_q;
  assign head_d  = pop ? next_idx(head_q) : head_q;
  assign count_d = count_q + count_t'(alloc) - count_t'(pop);

  for (genvar i = 0; i < Depth; i++) begin : gen_slot
    `CHL_FFLNR(mem_q[i], mem_d[i], mem_load[i])
  end

  `CHL_FF(done_q, done_d, '0)
  `CHL_FF(tail_q, tail_d, '0)
  `CHL_FF(head_q, head_d, '0)
  `CHL_FF(count_q, count_d, '0)
endmodule
