// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_demux` with a random source and a random sink per output. The source numbers its
// items and sends each to a random output. Every cycle every `valid_o` and `ready_o` must match the
// routing rule exactly, and the items must come out in order, each at the output it names. After
// `NumItems` items, the source offers each `sel_i` that names no output, which must be offered
// nowhere and never taken. Passes after that.

(* astli_test *)
module tb_chl_stream_demux;
  (* astli_sweep = "1, 2, 5" *)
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

  // The source's items: the output each goes to, and its number.
  typedef struct packed {
    idx_t        sel;
    int unsigned seq;
  } item_t;

  int unsigned sent;
  idx_t        next_sel;
  item_t       item;
  logic        item_valid;

  // A random output, new at every rising edge, so settled when the source takes it.
  initial begin
    forever begin
      @(posedge clk);
      next_sel <= idx_t'($urandom_range(NumOut - 1));
    end
  end

  // Source: numbered items to random outputs, with random gaps.
  chl_tb_stream_source #(
    .data_t  (item_t),
    .NumItems(NumItems)
  ) i_source (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .valid_percent_i(75),
    .data_i         (item_t'{sel: next_sel, seq: sent}),
    .valid_o        (item_valid),
    .ready_i        (in_ready),
    .data_o         (item),
    .count_o        (sent)
  );

  // After the last item, offer every `sel_i` that names no output for a few cycles each.
  logic bad_valid, source_done;
  idx_t bad_sel;

  initial begin
    bad_valid   = 1'b0;
    bad_sel     = '0;
    source_done = 1'b0;
    wait (sent == NumItems);
    for (int unsigned s = NumOut; s < NumSels; s++) begin
      @(negedge clk);
      bad_valid = 1'b1;
      bad_sel   = idx_t'(s);
      repeat (4) @(negedge clk);
    end
    @(negedge clk);
    bad_valid   = 1'b0;
    source_done = 1'b1;
  end

  assign in_valid = item_valid || bad_valid;
  assign sel      = bad_valid ? bad_sel : item.sel;

  // Sinks: random back-pressure, each on its own.
  for (genvar o = 0; o < NumOut; o++) begin : gen_sink
    chl_tb_stream_sink i_sink (
      .clk_i          (clk),
      .rst_ni         (rst_n),
      .ready_percent_i(75),
      .valid_i        (out_valid[o]),
      .ready_o        (out_ready[o]),
      .count_o        ()
    );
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
        if (item.seq != received) begin
          $fatal(1, "NumOut %0d: output %0d took item %0d, expected item %0d", NumOut, sel,
                 item.seq, received);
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
