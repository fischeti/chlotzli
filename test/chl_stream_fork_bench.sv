// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_fork` against a model of its marks. Every cycle, `valid_o` and `ready_o` must
// match the model exactly. First `NumItems` items are sent by a source that holds each until it is
// taken; there every output must take every item once, in order. Then, once `random_go_i` rises,
// the input toggles at random, so items are also withdrawn half taken; that breaks the valid/ready
// rule, so the testbench switches the cells' checks of it off first. Raises `held_done_o` after the
// first phase and `done_o` after both.

module chl_stream_fork_bench #(
  parameter int unsigned NumOut,
  parameter int unsigned NumItems  = 2000,
  /// Cycles of an input that toggles at random.
  parameter int unsigned NumRandom = 2000
) (
  input  logic clk_i,
  input  logic rst_ni,
  /// The held phase is over.
  output logic held_done_o,
  /// Start the random phase.
  input  logic random_go_i,
  output logic done_o
);
  logic in_valid, in_ready;
  logic [NumOut-1:0] out_valid, out_ready;

  chl_stream_fork #(
    .NumOut(NumOut)
  ) i_dut (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(in_valid),
    .ready_o(in_ready),
    .valid_o(out_valid),
    .ready_i(out_ready)
  );

  // Items accepted at the input; the item on offer is number `sent`.
  int unsigned sent;
  // Cycles of the random phase so far; it starts once every output took every item.
  int unsigned random_cycles;
  logic        held_phase;

  // Source: after the held phase, `valid` toggles at random every cycle.
  logic accepted;
  initial begin
    sent       = 0;
    in_valid   = 1'b0;
    held_phase = 1'b1;
    @(posedge rst_ni);
    forever begin
      @(posedge clk_i);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk_i);
      if (held_phase) begin
        if (!in_valid || accepted) in_valid = (sent < NumItems) && ($urandom_range(3) != 0);
      end else begin
        in_valid = ($urandom_range(1) == 0);
      end
    end
  end

  // Sinks: random back-pressure, each on its own; sometimes all ready, for full rate.
  initial begin
    out_ready = '0;
    forever begin
      @(negedge clk_i);
      if ($urandom_range(7) == 0) out_ready = '1;
      else for (int unsigned i = 0; i < NumOut; i++) out_ready[i] = ($urandom_range(2) != 0);
    end
  end

  // Model: the item on offer, the outputs that took it, and items received per output. The model
  // keeps its own item count, as `sent` changes at the same clock edge.
  int unsigned       item;
  logic [NumOut-1:0] taken;
  int unsigned       received[NumOut];
  logic all_received;

  initial begin
    item          = 0;
    taken         = '0;
    random_cycles = 0;
    held_done_o   = 1'b0;
    done_o        = 1'b0;
    for (int unsigned i = 0; i < NumOut; i++) received[i] = 0;
    @(posedge rst_ni);
    while (random_cycles < NumRandom) begin
      @(posedge clk_i);
      if (out_valid != ({NumOut{in_valid}} & ~taken)) begin
        $fatal(1, "NumOut %0d: valid_o %b, taken %b, valid_i %0b", NumOut, out_valid, taken,
               in_valid);
      end
      if (in_ready != (&(taken | out_ready))) begin
        $fatal(1, "NumOut %0d: ready_o %0b, taken %b, ready_i %b", NumOut, in_ready, taken,
               out_ready);
      end

      if (held_phase) begin
        for (int unsigned i = 0; i < NumOut; i++) begin
          if (out_valid[i] && out_ready[i]) begin
            if (received[i] != item) begin
              $fatal(1, "NumOut %0d: output %0d took item %0d, expected item %0d", NumOut, i, item,
                     received[i]);
            end
            received[i]++;
          end
        end
        if (in_valid && in_ready) item++;
        all_received = (item == NumItems);
        for (int unsigned i = 0; i < NumOut; i++) all_received &= (received[i] == NumItems);
        held_done_o = all_received;
        if (all_received && random_go_i) held_phase = 1'b0;
      end else begin
        random_cycles++;
      end

      if (!in_valid || in_ready) taken = '0;
      else taken |= out_valid & out_ready;
    end
    done_o = 1'b1;
  end
endmodule
