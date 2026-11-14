// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Carries items of any width from the `src_clk_i` domain to the `dst_clk_i` domain, one at a time,
// with valid/ready on both sides. Made for values that cross now and then, like settings: it holds
// a single item, where `chl_cdc_fifo` holds `Depth`.
//
// The source takes an item into a register and toggles a request bit; the request crosses to the
// destination through a `chl_sync` chain of `SyncStages` flops. A request that differs from the
// destination's acknowledge bit means an item waits: the destination offers it, and once it is
// taken toggles the acknowledge, which crosses back. The source takes the next item once the
// acknowledge it sees matches its request again. The item itself never crosses through a
// synchronizer: it holds in the source register from before the request toggles until after the
// acknowledge returns.
//
// One item takes about `SyncStages + 1` cycles of each clock to cross and as many to be
// acknowledged. `src_ready_o` and `dst_valid_o` come from registers, so neither side has a
// combinational path through the cell. Reset both sides together: a toggle left over on one side
// would look like an item or an acknowledge to the other.

`include "chlotzli/registers.svh"

module chl_cdc_handshake #(
  parameter type         data_t,
  parameter int unsigned SyncStages
) (
  input  logic  src_clk_i,
  input  logic  src_rst_ni,
  /// Input handshake, in the source domain.
  input  logic  src_valid_i,
  output logic  src_ready_o,
  input  data_t src_data_i,

  input  logic  dst_clk_i,
  input  logic  dst_rst_ni,
  /// Output handshake, in the destination domain.
  output logic  dst_valid_o,
  input  logic  dst_ready_i,
  output data_t dst_data_o
);
  // Source side: the item, the request toggle, and the acknowledge as the source sees it.
  data_t data_q;
  logic  req_q, req_d, ack_src, push;

  assign src_ready_o = (req_q == ack_src);
  assign push        = src_valid_i && src_ready_o;
  assign req_d       = req_q ^ push;

  `CHL_FFLNR(data_q, src_data_i, push, src_clk_i)
  `CHL_FF(req_q, req_d, 1'b0, src_clk_i, src_rst_ni)

  // Destination side: the acknowledge toggle, and the request as the destination sees it.
  logic ack_q, ack_d, req_dst, pop;

  assign dst_valid_o = (req_dst != ack_q);
  assign dst_data_o  = data_q;
  assign pop         = dst_valid_o && dst_ready_i;
  assign ack_d       = ack_q ^ pop;

  `CHL_FF(ack_q, ack_d, 1'b0, dst_clk_i, dst_rst_ni)

  chl_sync #(
    .Stages(SyncStages)
  ) i_req_sync (
    .clk_i (dst_clk_i),
    .rst_ni(dst_rst_ni),
    .d_i   (req_q),
    .q_o   (req_dst)
  );

  chl_sync #(
    .Stages(SyncStages)
  ) i_ack_sync (
    .clk_i (src_clk_i),
    .rst_ni(src_rst_ni),
    .d_i   (ack_q),
    .q_o   (ack_src)
  );
endmodule
