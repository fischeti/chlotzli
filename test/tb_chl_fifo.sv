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

  // Items taken at the input, which the source counts; it is done once it reaches `NumItems`.
  int unsigned sent;
  // Cycles since reset, to pick the random phase.
  int unsigned cycle;
  logic        in_burst, filling;
  // A random item, new at every rising edge, so settled when the source takes it.
  data_t       next_data;

  assign in_burst = (sent < NumBurst);
  assign filling  = ((cycle / PhaseLen) % 2) == 1;

  initial begin
    cycle = 0;
    forever begin
      @(posedge clk);
      if (rst_n) cycle <= cycle + 1;
      next_data <= data_t'($urandom());
    end
  end

  // Source: random items, back to back during the burst, with random gaps after it.
  chl_tb_stream_source #(
    .data_t  (data_t),
    .NumItems(NumItems)
  ) i_source (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .valid_percent_i(in_burst ? 100 : 75),
    .data_i         (next_data),
    .valid_o        (in_valid),
    .ready_i        (in_ready),
    .data_o         (in_data),
    .count_o        (sent)
  );

  // Sink: always ready during the burst; afterwards mostly ready or mostly stalled by phase.
  chl_tb_stream_sink i_sink (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .ready_percent_i(in_burst ? 100 : (filling ? 25 : 75)),
    .valid_i        (out_valid),
    .ready_o        (out_ready),
    .count_o        ()
  );

  // Flush: none during the burst, then now and then until the source is done.
  initial begin
    flush = 1'b0;
    forever begin
      @(negedge clk);
      flush = !in_burst && (sent < NumItems) && ($urandom_range(63) == 0);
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
    while (model.size() != 0) @(posedge clk);
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
