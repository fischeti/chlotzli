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
    VerySlowDst,
    /// A slow source, with three synchronizer stages.
    SlowSrcThreeStages,
    /// Equal rates.
    EqualRates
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
      '{2, 2, 50, 35},   // SlowSrcMinDepth
      '{4, 2, 35, 50},   // FastSrc
      '{8, 3, 50, 45},   // NearlyEqual
      '{16, 2, 20, 115}, // VerySlowDst
      '{4, 3, 45, 20},   // SlowSrcThreeStages
      '{8, 2, 50, 50}    // EqualRates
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

  initial begin
    src_clk = 1'b0;
    forever #(SrcHalf) src_clk = ~src_clk;
  end

  initial begin
    dst_clk = 1'b0;
    #3;
    forever #(DstHalf) dst_clk = ~dst_clk;
  end

  // Both resets start together; each side leaves reset on its own clock.
  initial begin
    src_rst_n = 1'b0;
    #(4 * (SrcHalf + DstHalf));
    @(negedge src_clk);
    src_rst_n = 1'b1;
  end

  initial begin
    dst_rst_n = 1'b0;
    #(4 * (SrcHalf + DstHalf));
    @(negedge dst_clk);
    dst_rst_n = 1'b1;
  end

  // Source: offer item `sent`, with random gaps; hold it until accepted.
  int unsigned sent;
  logic        accepted;
  initial begin
    sent      = 0;
    src_valid = 1'b0;
    src_data  = '0;
    @(posedge src_rst_n);
    while (sent < NumItems) begin
      @(posedge src_clk);
      accepted = src_valid && src_ready;
      if (accepted) sent++;
      @(negedge src_clk);
      if (!src_valid || accepted) begin
        src_valid = (sent < NumItems) && ($urandom_range(3) != 0);
        src_data  = data_t'(sent);
      end
    end
    src_valid = 1'b0;
  end

  // Sink: mostly ready or mostly stalled, by phase.
  int unsigned dst_cycle;
  initial begin
    dst_cycle = 0;
    dst_ready = 1'b0;
    forever begin
      @(negedge dst_clk);
      dst_cycle++;
      dst_ready = (((dst_cycle / PhaseLen) % 2) == 0) ? ($urandom_range(3) != 0) :
                  ($urandom_range(7) == 0);
    end
  end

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

  logic  stalled;
  data_t stalled_data;

  initial begin
    popped  = 0;
    stalled = 1'b0;
    done    = 1'b0;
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
      if (stalled && (!dst_valid || (dst_data != stalled_data))) begin
        $fatal(1, "depth %0d: output changed while stalled", Depth);
      end
      if (dst_valid && dst_ready) begin
        if (dst_data != data_t'(popped)) begin
          $fatal(1, "depth %0d: item %0d: got %0d", Depth, popped, dst_data);
        end
        popped++;
      end
      stalled      = dst_valid && !dst_ready;
      stalled_data = dst_data;
    end
    if (!saw_full) $fatal(1, "depth %0d: the FIFO never filled up", Depth);
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
