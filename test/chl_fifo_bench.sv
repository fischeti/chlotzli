// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_fifo` against a queue model. First a burst into a sink that is always ready, then
// random traffic that alternates between draining and filling the FIFO, with random flushes. Every
// cycle, `ready_o`, `valid_o`, `data_o` and `count_o` must match the model exactly. Raises `done_o`
// once `NumItems` items went in and the FIFO is empty again.

module chl_fifo_bench #(
  parameter int unsigned Depth,
  parameter int unsigned NumItems = 4000,
  /// Items sent back to back into a sink that is always ready, before the random phase.
  parameter int unsigned NumBurst = 200,
  /// Cycles of each random phase, which alternate between mostly ready and mostly stalled sinks.
  parameter int unsigned PhaseLen = 128
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] data_t;
  typedef logic [chl_pkg::count_width(Depth)-1:0] count_t;

  logic   flush, in_valid, in_ready, out_valid, out_ready;
  data_t  in_data, out_data;
  count_t count;

  chl_fifo #(
    .data_t(data_t),
    .Depth (Depth)
  ) i_dut (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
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
    @(posedge rst_ni);
    while (sent < NumItems) begin
      @(posedge clk_i);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk_i);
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
      @(negedge clk_i);
      if (rst_ni) cycle++;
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
    @(posedge rst_ni);
    forever begin
      @(posedge clk_i);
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
    done_o = 1'b0;
    @(posedge rst_ni);
    wait (sent == NumItems);
    // The model takes the last item at the same edge; let it.
    @(posedge clk_i);
    while (model.size() != 0) @(posedge clk_i);
    done_o = 1'b1;
  end
endmodule
