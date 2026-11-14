// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Valid/ready FIFO of `Depth` items from the `src_clk_i` domain to the `dst_clk_i` domain, which
// may run at any rate and phase relative to each other. Items pass through unchanged and in order.
//
// The items sit in a ring of `Depth` registers written in the source domain. Each side counts its
// own pointer in binary and sends it to the other side as Gray code through `chl_sync` chains of
// `SyncStages` flops: one bit changes per step, so the other side sees either the old or the new
// value, never a mix. The source writes an entry before its pointer step can reach the
// destination, so the destination reads only entries that hold still.
//
// Each side knows the other's pointer only with a delay of a few of its own cycles, so each side's
// count is safe for that side: `src_count_o` may be more than the items held, so the source never
// writes into a full FIFO; `dst_count_o` may be less, so the destination never reads from an empty
// one. `src_ready_o` is high whenever `src_count_o` is below `Depth`, `dst_valid_o` whenever
// `dst_count_o` is above zero. Both come from registers, so neither side has a combinational path
// through the FIFO. A step of a pointer takes about `SyncStages + 1` cycles of the other clock to
// be seen; to stream without gaps, `Depth` must cover that round trip.
//
// Reset both sides together: each side's reset clears its own pointers and synchronizers, and
// neither may hold items from before the other side's reset.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_cdc_fifo #(
  parameter type         data_t,
  parameter int unsigned Depth,
  parameter int unsigned SyncStages
) (
  input  logic  src_clk_i,
  input  logic  src_rst_ni,
  /// Input handshake, in the source domain.
  input  logic  src_valid_i,
  output logic  src_ready_o,
  input  data_t src_data_i,
  /// Items held as the source sees it, from 0 to `Depth`; at least the items held.
  output logic [chl_pkg::count_width(Depth)-1:0] src_count_o,

  input  logic  dst_clk_i,
  input  logic  dst_rst_ni,
  /// Output handshake, in the destination domain.
  output logic  dst_valid_o,
  input  logic  dst_ready_i,
  output data_t dst_data_o,
  /// Items held as the destination sees it, from 0 to `Depth`; at most the items held.
  output logic [chl_pkg::count_width(Depth)-1:0] dst_count_o
);
  `CHL_STATIC_ASSERT(depth, Depth >= 2, "Depth must be at least 2")
  `CHL_STATIC_ASSERT(depth_pow2, (Depth & (Depth - 1)) == 0, "Depth must be a power of two")

  localparam int unsigned AddrWidth = $clog2(Depth);
  // One more bit than an address, so a full ring and an empty one differ.
  localparam int unsigned PtrWidth  = AddrWidth + 1;

  typedef logic [AddrWidth-1:0] addr_t;
  typedef logic [PtrWidth-1:0] ptr_t;

  function automatic ptr_t bin_to_gray(ptr_t bin);
    return bin ^ (bin >> 1);
  endfunction

  function automatic ptr_t gray_to_bin(ptr_t gray);
    ptr_t bin;
    bin[PtrWidth-1] = gray[PtrWidth-1];
    for (int i = PtrWidth - 2; i >= 0; i--) bin[i] = bin[i+1] ^ gray[i];
    return bin;
  endfunction

  data_t mem_q[Depth];

  // Source side: the write pointer, binary and as Gray code, and the read pointer it sees.
  ptr_t             wr_ptr_q, wr_ptr_d, wr_gray_q, wr_gray_d, rd_gray_src, rd_ptr_src, src_count;
  logic [Depth-1:0] mem_load;
  logic             push;

  assign rd_ptr_src  = gray_to_bin(rd_gray_src);
  assign src_count   = wr_ptr_q - rd_ptr_src;
  assign src_ready_o = (src_count != ptr_t'(Depth));
  assign src_count_o = src_count;
  assign push        = src_valid_i && src_ready_o;
  assign wr_ptr_d    = wr_ptr_q + ptr_t'(push);
  assign wr_gray_d   = bin_to_gray(wr_ptr_d);

  for (genvar i = 0; i < Depth; i++) begin : gen_entry
    assign mem_load[i] = push && (addr_t'(wr_ptr_q) == addr_t'(i));
    `CHL_FFLNR(mem_q[i], src_data_i, mem_load[i], src_clk_i)
  end

  `CHL_FF(wr_ptr_q, wr_ptr_d, '0, src_clk_i, src_rst_ni)
  `CHL_FF(wr_gray_q, wr_gray_d, '0, src_clk_i, src_rst_ni)

  // Destination side: the read pointer, binary and as Gray code, and the write pointer it sees.
  ptr_t rd_ptr_q, rd_ptr_d, rd_gray_q, rd_gray_d, wr_gray_dst, wr_ptr_dst, dst_count;
  logic pop;

  assign wr_ptr_dst  = gray_to_bin(wr_gray_dst);
  assign dst_count   = wr_ptr_dst - rd_ptr_q;
  assign dst_valid_o = (dst_count != '0);
  assign dst_count_o = dst_count;
  assign dst_data_o  = mem_q[addr_t'(rd_ptr_q)];
  assign pop         = dst_valid_o && dst_ready_i;
  assign rd_ptr_d    = rd_ptr_q + ptr_t'(pop);
  assign rd_gray_d   = bin_to_gray(rd_ptr_d);

  `CHL_FF(rd_ptr_q, rd_ptr_d, '0, dst_clk_i, dst_rst_ni)
  `CHL_FF(rd_gray_q, rd_gray_d, '0, dst_clk_i, dst_rst_ni)

  // The Gray pointers cross one bit at a time; each comes straight from a register.
  for (genvar b = 0; b < PtrWidth; b++) begin : gen_sync
    chl_sync #(
      .Stages(SyncStages)
    ) i_wr_sync (
      .clk_i (dst_clk_i),
      .rst_ni(dst_rst_ni),
      .d_i   (wr_gray_q[b]),
      .q_o   (wr_gray_dst[b])
    );

    chl_sync #(
      .Stages(SyncStages)
    ) i_rd_sync (
      .clk_i (src_clk_i),
      .rst_ni(src_rst_ni),
      .d_i   (rd_gray_q[b]),
      .q_o   (rd_gray_src[b])
    );
  end
endmodule
