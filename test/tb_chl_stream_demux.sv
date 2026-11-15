// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_demux` with a random source and a random sink per output. The source numbers its
// items and sends each to a random output. Every cycle every `valid_o` and `ready_o` must match the
// routing rule exactly, and the items must come out in order, each at the output it names. After
// `NumItems` items, the source offers each `sel_i` that names no output, which must be offered
// nowhere and never taken. Passes after that.

(* astli_test *)
module tb_chl_stream_demux;
  (* astli_sweep = "1, 2, 3, 5, 8" *)
  parameter int unsigned NumOut = 1;
  parameter int unsigned NumItems = 2000;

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

  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumOut);
  localparam int unsigned NumSels  = 2 ** IdxWidth;

  typedef logic [IdxWidth-1:0] idx_t;

  logic in_valid, in_ready;
  idx_t sel;
  logic [NumOut-1:0] out_valid, out_ready;

  chl_stream_demux #(
    .NumOut(NumOut)
  ) i_dut (
    .valid_i(in_valid),
    .ready_o(in_ready),
    .sel_i  (sel),
    .valid_o(out_valid),
    .ready_i(out_ready)
  );

  // Source: offer the next numbered item to a random output, with random gaps; hold it until
  // accepted. Then offer every `sel_i` that names no output for a few cycles each.
  int unsigned sent, seq;
  logic        accepted, source_done;
  initial begin
    sent        = 0;
    seq         = 0;
    in_valid    = 1'b0;
    sel         = '0;
    source_done = 1'b0;
    @(posedge rst_n);
    while (sent < NumItems) begin
      @(posedge clk);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk);
      if (!in_valid || accepted) begin
        in_valid = (sent < NumItems) && ($urandom_range(3) != 0);
        sel      = idx_t'($urandom_range(NumOut - 1));
        seq      = sent;
      end
    end
    for (int unsigned s = NumOut; s < NumSels; s++) begin
      @(negedge clk);
      in_valid = 1'b1;
      sel      = idx_t'(s);
      repeat (4) @(negedge clk);
    end
    @(negedge clk);
    in_valid    = 1'b0;
    source_done = 1'b1;
  end

  // Sinks: random back-pressure, each on its own.
  initial begin
    out_ready = '0;
    forever begin
      @(negedge clk);
      for (int unsigned i = 0; i < NumOut; i++) out_ready[i] = ($urandom_range(3) != 0);
    end
  end

  // Items taken at the outputs, in total.
  int unsigned received;
  logic        in_range;
  logic [NumOut-1:0] expected_valid;
  logic expected_ready;

  initial begin
    received = 0;
    done     = 1'b0;
    @(posedge rst_n);
    while (!source_done) begin
      @(posedge clk);
      in_range       = (int'(sel) < NumOut);
      expected_valid = (in_valid && in_range) ? (NumOut'(1) << sel) : '0;
      expected_ready = in_range && out_ready[sel];
      if (out_valid != expected_valid) begin
        $fatal(1, "NumOut %0d: valid_o %b for valid_i %0b, sel_i %0d", NumOut, out_valid, in_valid,
               sel);
      end
      if (in_ready != expected_ready) begin
        $fatal(1, "NumOut %0d: ready_o %0b for sel_i %0d, ready_i %b", NumOut, in_ready, sel,
               out_ready);
      end
      if (in_valid && in_ready) begin
        if (seq != received) begin
          $fatal(1, "NumOut %0d: output %0d took item %0d, expected item %0d", NumOut, sel, seq,
                 received);
        end
        received++;
      end
    end
    if (received != NumItems) begin
      $fatal(1, "NumOut %0d: %0d items came out, expected %0d", NumOut, received, NumItems);
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
