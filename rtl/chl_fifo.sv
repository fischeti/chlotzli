// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Valid/ready FIFO of `Depth` items. Items pass through unchanged and in order, with one cycle of
// latency. It takes an item whenever it holds fewer than `Depth`, and offers one whenever it holds
// any; both depend on its state alone, so there is no combinational path between the handshakes.
// From `Depth = 2` it runs at full throughput; `Depth = 1` takes every other cycle at most.
//
// `flush_i` drops every item held. While it is high, `ready_o` is low, so no item is accepted only
// to be dropped; an item handed on at the output in that cycle is delivered.
//
// The items sit in a ring of `Depth` registers that are written once and never moved; `data_o`
// comes from a `Depth`:1 mux on the read pointer. Any `Depth` from 1 works, powers of two or not.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_fifo #(
  parameter type         data_t,
  parameter int unsigned Depth
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  /// Drop every item held.
  input  logic  flush_i,
  /// Input handshake.
  input  logic  valid_i,
  output logic  ready_o,
  input  data_t data_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o,
  /// Number of items held, from 0 to `Depth`.
  output logic [chl_pkg::count_width(Depth)-1:0] count_o
);
  localparam int unsigned PtrWidth   = chl_pkg::idx_width(Depth);
  localparam int unsigned CountWidth = chl_pkg::count_width(Depth);

  typedef logic [PtrWidth-1:0] ptr_t;
  typedef logic [CountWidth-1:0] count_t;

  `CHL_STATIC_ASSERT(depth, Depth >= 1, "Depth must be at least 1")

  // Next ring position, wrapping after `Depth - 1`.
  function automatic ptr_t next_ptr(ptr_t ptr);
    return (ptr == ptr_t'(Depth - 1)) ? '0 : ptr + ptr_t'(1);
  endfunction

  data_t            mem_q[Depth];
  logic [Depth-1:0] mem_load;
  ptr_t             wr_ptr_q, wr_ptr_d, rd_ptr_q, rd_ptr_d;
  count_t           count_q, count_d;
  logic             push, pop;

  assign push    = valid_i && ready_o;
  assign pop     = valid_o && ready_i;
  assign ready_o = !flush_i && (count_q != count_t'(Depth));
  assign valid_o = (count_q != '0);
  assign data_o  = mem_q[rd_ptr_q];
  assign count_o = count_q;

  // No push happens while flushing, so a flush only has to reset the state.
  always_comb begin
    wr_ptr_d = wr_ptr_q;
    rd_ptr_d = rd_ptr_q;
    count_d  = count_q + count_t'(push) - count_t'(pop);
    if (push) wr_ptr_d = next_ptr(wr_ptr_q);
    if (pop) rd_ptr_d = next_ptr(rd_ptr_q);
    if (flush_i) begin
      wr_ptr_d = '0;
      rd_ptr_d = '0;
      count_d  = '0;
    end
  end

  for (genvar i = 0; i < Depth; i++) begin : gen_entry
    assign mem_load[i] = push && (wr_ptr_q == ptr_t'(i));
    `CHL_FFLNR(mem_q[i], data_i, mem_load[i])
  end

  `CHL_FF(wr_ptr_q, wr_ptr_d, '0)
  `CHL_FF(rd_ptr_q, rd_ptr_d, '0)
  `CHL_FF(count_q, count_d, '0)
endmodule
