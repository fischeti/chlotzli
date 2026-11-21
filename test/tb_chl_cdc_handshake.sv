// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_cdc_handshake` between two clocks of its own, whose edges never meet: half periods are
// multiples of 5 and the destination clock starts 3 later. A numbered source with random gaps
// feeds a sink with random back-pressure. Every item must come out once and in order, and a
// stalled output must hold. At most one item may be in flight: on every source edge `src_ready_o`
// may be high only once the last item was taken, and on every destination edge `dst_valid_o` may
// be high only while one item is in flight. Passes after `NumItems` items. The configurations pair
// a fast source with a slow destination and the reverse, with two synchronizer stages, and nearly
// equal rates, with three.

`include "chlotzli/assertions.svh"

(* astli_test *)
module tb_chl_cdc_handshake;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A fast source into a slow destination.
    FastSrc,
    /// A slow source into a fast destination.
    SlowSrc,
    /// Nearly equal rates, with three synchronizer stages.
    NearlyEqual
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = FastSrc;
  parameter int unsigned NumItems = 1000;

  typedef struct packed {
    int unsigned sync_stages;
    int unsigned src_half;
    int unsigned dst_half;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{2, 20, 50}, // FastSrc
      '{2, 50, 20}, // SlowSrc
      '{3, 50, 45}  // NearlyEqual
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned SyncStages = Cfg.sync_stages;
  localparam int unsigned SrcHalf    = Cfg.src_half;
  localparam int unsigned DstHalf    = Cfg.dst_half;

  logic done;
  typedef logic [15:0] data_t;

  logic  src_clk, src_rst_n, src_valid, src_ready;
  logic  dst_clk, dst_rst_n, dst_valid, dst_ready;
  data_t src_data, dst_data;

  chl_cdc_handshake #(
    .data_t    (data_t),
    .SyncStages(SyncStages)
  ) i_dut (
    .src_clk_i  (src_clk),
    .src_rst_ni (src_rst_n),
    .src_valid_i(src_valid),
    .src_ready_o(src_ready),
    .src_data_i (src_data),
    .dst_clk_i  (dst_clk),
    .dst_rst_ni (dst_rst_n),
    .dst_valid_o(dst_valid),
    .dst_ready_i(dst_ready),
    .dst_data_o (dst_data)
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

  // Sink: random back-pressure.
  chl_tb_stream_sink i_sink (
    .clk_i          (dst_clk),
    .rst_ni         (dst_rst_n),
    .ready_percent_i(67),
    .valid_i        (dst_valid),
    .ready_o        (dst_ready),
    .count_o        ()
  );

  // A stalled output holds.
  `CHL_ASSERT_STREAM(dst, dst_valid, dst_ready, dst_data, dst_clk, dst_rst_n)

  // Items pushed and popped, each counted on its own clock. The edges never meet, so each side may
  // read the other side's count.
  int unsigned pushed, popped;

  initial begin
    pushed = 0;
    @(posedge src_rst_n);
    forever begin
      @(posedge src_clk);
      if (src_ready && (pushed != popped)) begin
        $fatal(1, "SyncStages %0d: src_ready_o high with item %0d not yet taken", SyncStages,
               popped);
      end
      if (src_valid && src_ready) pushed++;
    end
  end

  initial begin
    popped = 0;
    done   = 1'b0;
    @(posedge dst_rst_n);
    while (popped < NumItems) begin
      @(posedge dst_clk);
      if (dst_valid && (pushed != popped + 1)) begin
        $fatal(1, "SyncStages %0d: dst_valid_o high with %0d items in flight", SyncStages,
               pushed - popped);
      end
      if (dst_valid && dst_ready) begin
        if (dst_data != data_t'(popped)) begin
          $fatal(1, "SyncStages %0d: item %0d: got %0d", SyncStages, popped, dst_data);
        end
        popped++;
      end
    end
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
