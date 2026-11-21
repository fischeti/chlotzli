// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_cdc_fifo` between two clocks of its own, whose edges never meet: half periods are
// multiples of 5 and the destination clock starts 3 later. A numbered source with random gaps
// feeds a sink whose back-pressure alternates between draining and filling the FIFO. Every item
// must come out once and in order, and a stalled output must hold. On every source edge
// `src_count_o` must be at least the items held, and `src_ready_o` high exactly below `Depth`; on
// every destination edge `dst_count_o` must be at most the items held, and `dst_valid_o` high
// exactly above zero. The FIFO must fill up at least once. Passes after `NumItems` items. The
// configurations pair a fast source with a slow destination, the reverse, nearly equal rates, and a
// very slow destination, over several depths and synchronizer lengths.

`include "chlotzli/assertions.svh"

(* astli_test *)
module tb_chl_cdc_fifo;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// The smallest FIFO, from a slow source into a fast destination.
    SlowSrcMinDepth,
    /// A fast source into a slow destination.
    FastSrc,
    /// Nearly equal rates, with three synchronizer stages.
    NearlyEqual,
    /// A very slow destination, into a deep FIFO.
    VerySlowDst
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = SlowSrcMinDepth;
  parameter int unsigned NumItems = 3000;
  /// Destination cycles of each sink phase, which alternate between mostly ready and mostly
  /// stalled.
  parameter int unsigned PhaseLen = 100;

  typedef struct packed {
    int unsigned depth;
    int unsigned sync_stages;
    int unsigned src_half;
    int unsigned dst_half;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{2, 2, 50, 35},  // SlowSrcMinDepth
      '{4, 2, 35, 50},  // FastSrc
      '{8, 3, 50, 45},  // NearlyEqual
      '{16, 2, 20, 115} // VerySlowDst
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned Depth      = Cfg.depth;
  localparam int unsigned SyncStages = Cfg.sync_stages;
  localparam int unsigned SrcHalf    = Cfg.src_half;
  localparam int unsigned DstHalf    = Cfg.dst_half;

  logic done;
  typedef logic [15:0] data_t;
  typedef logic [chl_pkg::count_width(Depth)-1:0] count_t;

  logic   src_clk, src_rst_n, src_valid, src_ready;
  logic   dst_clk, dst_rst_n, dst_valid, dst_ready;
  data_t  src_data, dst_data;
  count_t src_count, dst_count;

  chl_cdc_fifo #(
    .data_t    (data_t),
    .Depth     (Depth),
    .SyncStages(SyncStages)
  ) i_dut (
    .src_clk_i  (src_clk),
    .src_rst_ni (src_rst_n),
    .src_valid_i(src_valid),
    .src_ready_o(src_ready),
    .src_data_i (src_data),
    .src_count_o(src_count),
    .dst_clk_i  (dst_clk),
    .dst_rst_ni (dst_rst_n),
    .dst_valid_o(dst_valid),
    .dst_ready_i(dst_ready),
    .dst_data_o (dst_data),
    .dst_count_o(dst_count)
  );

  // Both resets start together and hold for `ResetTime` at least, rounded up to whole cycles of
  // their own clock, so each side sees several edges of the other in reset. The destination clock
  // starts 3 later, so the edges never meet.
  localparam int unsigned ResetTime = 4 * (SrcHalf + DstHalf);

  chl_tb_clk_rst #(
    .HalfPeriod (SrcHalf),
    .ResetCycles((ResetTime + 2 * SrcHalf - 1) / (2 * SrcHalf))
  ) i_src_clk_rst (
    .clk_o (src_clk),
    .rst_no(src_rst_n)
  );

  chl_tb_clk_rst #(
    .HalfPeriod (DstHalf),
    .Offset     (3),
    .ResetCycles((ResetTime + 2 * DstHalf - 1) / (2 * DstHalf))
  ) i_dst_clk_rst (
    .clk_o (dst_clk),
    .rst_no(dst_rst_n)
  );

  // Source: numbered items, with random gaps.
  int unsigned sent;

  chl_tb_stream_source #(
    .data_t  (data_t),
    .NumItems(NumItems)
  ) i_source (
    .clk_i          (src_clk),
    .rst_ni         (src_rst_n),
    .valid_percent_i(75),
    .data_i         (data_t'(sent)),
    .valid_o        (src_valid),
    .ready_i        (src_ready),
    .data_o         (src_data),
    .count_o        (sent)
  );

  // Destination cycles, to pick the sink's phase.
  int unsigned dst_cycle;

  initial begin
    dst_cycle = 0;
    forever begin
      @(posedge dst_clk);
      dst_cycle <= dst_cycle + 1;
    end
  end

  // Sink: mostly ready or mostly stalled, by phase.
  chl_tb_stream_sink i_sink (
    .clk_i          (dst_clk),
    .rst_ni         (dst_rst_n),
    .ready_percent_i((((dst_cycle / PhaseLen) % 2) == 0) ? 75 : 12),
    .valid_i        (dst_valid),
    .ready_o        (dst_ready),
    .count_o        ()
  );

  // A stalled output holds.
  `CHL_ASSERT_STREAM(dst, dst_valid, dst_ready, dst_data, dst_clk, dst_rst_n)

  // Items pushed and popped, each counted on its own clock. The edges never meet, so each side may
  // read the other side's count.
  int unsigned pushed, popped;
  logic        saw_full;

  initial begin
    pushed   = 0;
    saw_full = 1'b0;
    @(posedge src_rst_n);
    forever begin
      @(posedge src_clk);
      if (src_count > Depth) $fatal(1, "depth %0d: src_count_o %0d", Depth, src_count);
      if (int'(src_count) < pushed - popped) begin
        $fatal(1, "depth %0d: src_count_o %0d below the %0d items held", Depth, src_count,
               pushed - popped);
      end
      if (src_ready != (src_count != count_t'(Depth))) begin
        $fatal(1, "depth %0d: src_ready_o %0b at count %0d", Depth, src_ready, src_count);
      end
      if (src_count == count_t'(Depth)) saw_full = 1'b1;
      if (src_valid && src_ready) pushed++;
    end
  end

  initial begin
    popped = 0;
    done   = 1'b0;
    @(posedge dst_rst_n);
    while (popped < NumItems) begin
      @(posedge dst_clk);
      if (int'(dst_count) > pushed - popped) begin
        $fatal(1, "depth %0d: dst_count_o %0d above the %0d items held", Depth, dst_count,
               pushed - popped);
      end
      if (dst_valid != (dst_count != '0)) begin
        $fatal(1, "depth %0d: dst_valid_o %0b at count %0d", Depth, dst_valid, dst_count);
      end
      if (dst_valid && dst_ready) begin
        if (dst_data != data_t'(popped)) begin
          $fatal(1, "depth %0d: item %0d: got %0d", Depth, popped, dst_data);
        end
        popped++;
      end
    end
    if (!saw_full) $fatal(1, "depth %0d: the FIFO never filled up", Depth);
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
