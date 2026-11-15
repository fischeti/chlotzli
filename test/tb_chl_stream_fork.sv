// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_fork` against a model of its marks. Every cycle, `valid_o` and `ready_o` must
// match the model exactly. First `NumItems` items are sent by a source that holds each until it is
// taken; there every output must take every item once, in order. Then the input toggles at
// random, so items are also withdrawn half taken; that breaks the valid/ready rule, so the test
// switches the cells' checks of it off first. Passes after both phases.

(* astli_test *)
module tb_chl_stream_fork;
  (* astli_sweep = "1, 2, 3, 7" *)
  parameter int unsigned NumOut = 1;
  parameter int unsigned NumItems  = 2000;
  /// Cycles of an input that toggles at random.
  parameter int unsigned NumRandom = 2000;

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

  logic in_valid, in_ready;
  logic [NumOut-1:0] out_valid, out_ready;

  chl_stream_fork #(
    .NumOut(NumOut)
  ) i_dut (
    .clk_i  (clk),
    .rst_ni (rst_n),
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
    @(posedge rst_n);
    forever begin
      @(posedge clk);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk);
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
      @(negedge clk);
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
    done          = 1'b0;
    for (int unsigned i = 0; i < NumOut; i++) received[i] = 0;
    @(posedge rst_n);
    while (random_cycles < NumRandom) begin
      @(posedge clk);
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
        // The random phase withdraws items, which the fork's own check reports; switch the checks
        // off first. `$assertoff` acts on every assertion.
        if (all_received) begin
          $assertoff;
          held_phase = 1'b0;
        end
      end else begin
        random_cycles++;
      end

      if (!in_valid || in_ready) taken = '0;
      else taken |= out_valid & out_ready;
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
