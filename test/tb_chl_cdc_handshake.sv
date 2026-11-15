// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_cdc_handshake` between two clocks of its own, whose edges never meet: half periods are
// multiples of 5 and the destination clock starts 3 later. A numbered source with random gaps
// feeds a sink with random back-pressure. Every item must come out once and in order, and a
// stalled output must hold. At most one item may be in flight: on every source edge `src_ready_o`
// may be high only once the last item was taken, and on every destination edge `dst_valid_o` may
// be high only while one item is in flight. Passes after `NumItems` items. The configurations pair a fast
// source with a slow destination, the reverse, nearly equal rates, and very unequal rates both
// ways, with two and three synchronizer stages.

(* astli_test *)
module tb_chl_cdc_handshake;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A fast source into a slow destination.
    FastSrc,
    /// A slow source into a fast destination.
    SlowSrc,
    /// Nearly equal rates, with three synchronizer stages.
    NearlyEqual,
    /// A very fast source into a very slow destination.
    VeryFastSrc,
    /// The reverse, with three synchronizer stages.
    VerySlowSrc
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
      '{2, 20, 50},  // FastSrc
      '{2, 50, 20},  // SlowSrc
      '{3, 50, 45},  // NearlyEqual
      '{2, 15, 120}, // VeryFastSrc
      '{3, 120, 15}  // VerySlowSrc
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

  // Sink: random back-pressure.
  initial begin
    dst_ready = 1'b0;
    forever begin
      @(negedge dst_clk);
      dst_ready = ($urandom_range(2) != 0);
    end
  end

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

  logic  stalled;
  data_t stalled_data;

  initial begin
    popped  = 0;
    stalled = 1'b0;
    done    = 1'b0;
    @(posedge dst_rst_n);
    while (popped < NumItems) begin
      @(posedge dst_clk);
      if (dst_valid && (pushed != popped + 1)) begin
        $fatal(1, "SyncStages %0d: dst_valid_o high with %0d items in flight", SyncStages,
               pushed - popped);
      end
      if (stalled && (!dst_valid || (dst_data != stalled_data))) begin
        $fatal(1, "SyncStages %0d: output changed while stalled", SyncStages);
      end
      if (dst_valid && dst_ready) begin
        if (dst_data != data_t'(popped)) begin
          $fatal(1, "SyncStages %0d: item %0d: got %0d", SyncStages, popped, dst_data);
        end
        popped++;
      end
      stalled      = dst_valid && !dst_ready;
      stalled_data = dst_data;
    end
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
