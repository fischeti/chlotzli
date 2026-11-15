// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_fifo` against a queue model. First a burst into a sink that is always ready, then
// random traffic that alternates between draining and filling the FIFO, with random flushes. Every
// cycle, `ready_o`, `valid_o`, `data_o` and `count_o` must match the model exactly. Passes once
// `NumItems` items went in and the FIFO is empty again. The depths cover the half-throughput
// single entry, the smallest full-rate FIFO, and both a non-power-of-two and a power-of-two ring.

(* astli_test *)
module tb_chl_fifo;
  (* astli_sweep = "1, 2, 3, 8" *)
  parameter int unsigned Depth = 1;
  parameter int unsigned NumItems = 4000;
  /// Items sent back to back into a sink that is always ready, before the random phase.
  parameter int unsigned NumBurst = 200;
  /// Cycles of each random phase, which alternate between mostly ready and mostly stalled sinks.
  parameter int unsigned PhaseLen = 128;

  logic clk, rst_n, done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end

  typedef logic [15:0] data_t;
  typedef logic [chl_pkg::count_width(Depth)-1:0] count_t;

  logic   flush, in_valid, in_ready, out_valid, out_ready;
  data_t  in_data, out_data;
  count_t count;

  chl_fifo #(
    .data_t(data_t),
    .Depth (Depth)
  ) i_dut (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .flush_i(flush),
    .valid_i(in_valid),
    .ready_o(in_ready),
    .data_i (in_data),
    .valid_o(out_valid),
    .ready_i(out_ready),
    .data_o (out_data),
    .count_o(count)
  );

  // Items accepted at the input; the source is done once it reaches `NumItems`.
  int unsigned sent;
  // Cycles since reset, to pick the random phase.
  int unsigned cycle;
  logic        in_burst, filling;

  assign in_burst = (sent < NumBurst);
  assign filling  = ((cycle / PhaseLen) % 2) == 1;

  // Source: offer a random item, with random gaps after the burst; hold it until accepted.
  // The handshake is sampled at the clock edge, then the next item is driven at the falling edge.
  logic accepted;
  initial begin
    sent     = 0;
    in_valid = 1'b0;
    in_data  = '0;
    @(posedge rst_n);
    while (sent < NumItems) begin
      @(posedge clk);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk);
      if (!in_valid || accepted) begin
        in_valid = (sent < NumItems) && (in_burst || ($urandom_range(3) != 0));
        in_data  = data_t'($urandom());
      end
    end
  end

  // Sink and flush: always ready and no flush during the burst; afterwards the sink is mostly
  // ready or mostly stalled by phase, and a flush comes now and then until the source is done.
  initial begin
    cycle     = 0;
    out_ready = 1'b0;
    flush     = 1'b0;
    forever begin
      @(negedge clk);
      if (rst_n) cycle++;
      if (in_burst) begin
        out_ready = 1'b1;
        flush     = 1'b0;
      end else begin
        out_ready = filling ? ($urandom_range(3) == 0) : ($urandom_range(3) != 0);
        flush     = (sent < NumItems) && ($urandom_range(63) == 0);
      end
    end
  end

  // Model: the items the FIFO must hold, oldest first.
  data_t model[$];

  initial begin
    @(posedge rst_n);
    forever begin
      @(posedge clk);
      if (count != count_t'(model.size())) begin
        $fatal(1, "depth %0d: count %0d, expected %0d", Depth, count, model.size());
      end
      if (out_valid != (model.size() != 0)) begin
        $fatal(1, "depth %0d: valid_o %0b with %0d items", Depth, out_valid, model.size());
      end
      if (in_ready != (!flush && (model.size() < Depth))) begin
        $fatal(1, "depth %0d: ready_o %0b with %0d items, flush %0b", Depth, in_ready, model.size(),
               flush);
      end
      if (out_valid && (out_data != model[0])) begin
        $fatal(1, "depth %0d: data_o %0h, expected %0h", Depth, out_data, model[0]);
      end
      if (out_valid && out_ready) void'(model.pop_front());
      if (flush) model.delete();
      else if (in_valid && in_ready) model.push_back(in_data);
    end
  end

  // Done once every item went in and the sink drained the FIFO.
  initial begin
    done = 1'b0;
    @(posedge rst_n);
    wait (sent == NumItems);
    // The model takes the last item at the same edge; let it.
    @(posedge clk);
    while (model.size() != 0) @(posedge clk);
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
