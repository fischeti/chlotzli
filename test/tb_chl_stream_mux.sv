// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_mux` with a random source per input and a random sink. Each item carries its
// input and sequence number. `sel_i` takes a random value, any the width allows, whenever the
// output is not waiting; it holds while it is. Every cycle `valid_o` and every `ready_o` must match
// the selection rule exactly, and an offered `data_o` must be the chosen input's item. Every item
// must be taken once, in order per input. Passes once every input sent `NumItems` items.

(* astli_test *)
module tb_chl_stream_mux;
  (* astli_sweep = "1, 2, 3, 5, 8" *)
  parameter int unsigned NumIn = 1;
  /// Items per input.
  parameter int unsigned NumItems = 500;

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

  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumIn);
  localparam int unsigned NumSels  = 2 ** IdxWidth;

  typedef logic [IdxWidth-1:0] idx_t;
  typedef struct packed {
    logic [7:0]  src;
    logic [15:0] seq;
  } item_t;

  logic [NumIn-1:0]  in_valid, in_ready;
  item_t [NumIn-1:0] in_data;
  idx_t  sel;
  logic  out_valid, out_ready;
  item_t out_data;

  chl_stream_mux #(
    .data_t(item_t),
    .NumIn (NumIn)
  ) i_dut (
    .valid_i(in_valid),
    .ready_o(in_ready),
    .data_i (in_data),
    .sel_i  (sel),
    .valid_o(out_valid),
    .ready_i(out_ready),
    .data_o (out_data)
  );

  // Sources: offer the next item of each input, with random gaps; hold it until accepted.
  for (genvar i = 0; i < NumIn; i++) begin : gen_source
    int unsigned sent;
    logic        valid, accepted;
    item_t       data;

    assign in_valid[i] = valid;
    assign in_data[i]  = data;

    initial begin
      sent  = 0;
      valid = 1'b0;
      data  = '0;
      @(posedge rst_n);
      while (sent < NumItems) begin
        @(posedge clk);
        accepted = valid && in_ready[i];
        if (accepted) sent++;
        @(negedge clk);
        if (!valid || accepted) begin
          valid = (sent < NumItems) && ($urandom_range(3) != 0);
          data  = '{src: 8'(i), seq: 16'(sent)};
        end
      end
      @(negedge clk);
      valid = 1'b0;
    end
  end

  // Selection: a new random `sel_i` unless the output waited in the last cycle.
  logic waited;
  initial begin
    sel = '0;
    forever begin
      @(posedge clk);
      waited = out_valid && !out_ready;
      @(negedge clk);
      if (!waited) sel = idx_t'($urandom_range(NumSels - 1));
    end
  end

  // Sink: random back-pressure.
  initial begin
    out_ready = 1'b0;
    forever begin
      @(negedge clk);
      out_ready = ($urandom_range(3) != 0);
    end
  end

  // Items taken from each input so far.
  int unsigned      taken[NumIn];
  logic             in_range, expected_valid, all_taken;
  logic [NumIn-1:0] expected_ready;

  initial begin
    for (int unsigned i = 0; i < NumIn; i++) taken[i] = 0;
    done      = 1'b0;
    all_taken = 1'b0;
    @(posedge rst_n);
    while (!all_taken) begin
      @(posedge clk);
      in_range       = (int'(sel) < NumIn);
      expected_valid = in_range && in_valid[sel];
      expected_ready = in_range ? ((NumIn'(1) << sel) & {NumIn{out_ready}}) : '0;
      if (out_valid != expected_valid) begin
        $fatal(1, "NumIn %0d: valid_o %0b for valid_i %b, sel_i %0d", NumIn, out_valid, in_valid,
               sel);
      end
      if (in_ready != expected_ready) begin
        $fatal(1, "NumIn %0d: ready_o %b for sel_i %0d, ready_i %0b", NumIn, in_ready, sel,
               out_ready);
      end
      if (out_valid && (out_data != in_data[sel])) begin
        $fatal(1, "NumIn %0d: data_o %0d/%0d, but input %0d offers %0d/%0d", NumIn, out_data.src,
               out_data.seq, sel, in_data[sel].src, in_data[sel].seq);
      end
      if (out_valid && out_ready) begin
        if ((out_data.src != 8'(sel)) || (out_data.seq != 16'(taken[sel]))) begin
          $fatal(1, "NumIn %0d: took item %0d/%0d from input %0d, expected item %0d", NumIn,
                 out_data.src, out_data.seq, sel, taken[sel]);
        end
        taken[sel]++;
      end
      all_taken = 1'b1;
      for (int unsigned i = 0; i < NumIn; i++) if (taken[i] != NumItems) all_taken = 1'b0;
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
