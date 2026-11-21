// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_mux` with a random source per input and a random sink. Each item carries its
// input and sequence number. `sel_i` takes a random value, any the width allows, whenever the
// output is not waiting; it holds while it is. Every cycle `valid_o` and every `ready_o` must match
// the selection rule exactly, and an offered `data_o` must be the chosen input's item. Every item
// must be taken once, in order per input. Passes once every input sent `NumItems` items.

(* astli_test *)
module tb_chl_stream_mux;
  (* astli_sweep = "1, 2, 5" *)
  parameter int unsigned NumIn = 1;
  /// Items per input.
  parameter int unsigned NumItems = 500;

  logic clk, rst_n, done;

  chl_tb_clk_rst i_clk_rst (
    .clk_o (clk),
    .rst_no(rst_n)
  );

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

  // Sources: the numbered items of each input, with random gaps. Items taken per input.
  int unsigned sent[NumIn];

  for (genvar i = 0; i < NumIn; i++) begin : gen_source
    chl_tb_stream_source #(
      .data_t  (item_t),
      .NumItems(NumItems)
    ) i_source (
      .clk_i          (clk),
      .rst_ni         (rst_n),
      .valid_percent_i(75),
      .data_i         (item_t'{src: 8'(i), seq: 16'(sent[i])}),
      .valid_o        (in_valid[i]),
      .ready_i        (in_ready[i]),
      .data_o         (in_data[i]),
      .count_o        (sent[i])
    );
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

  // Sink: random back-pressure. Items taken at the output.
  int unsigned taken;

  chl_tb_stream_sink i_sink (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .ready_percent_i(75),
    .valid_i        (out_valid),
    .ready_o        (out_ready),
    .count_o        (taken)
  );

  // Every item comes out once, from the input `sel_i` names, in order per input.
  chl_tb_stream_scoreboard #(
    .data_t(item_t),
    .NumIn (NumIn)
  ) i_scoreboard (
    .clk_i      (clk),
    .rst_ni     (rst_n),
    .in_valid_i (in_valid),
    .in_ready_i (in_ready),
    .in_data_i  (in_data),
    .out_valid_i(out_valid),
    .out_ready_i(out_ready),
    .out_data_i (out_data),
    .out_idx_i  (sel),
    .count_o    ()
  );

  logic             in_range, expected_valid;
  logic [NumIn-1:0] expected_ready;

  initial begin
    done = 1'b0;
    @(posedge rst_n);
    while (taken < NumIn * NumItems) begin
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
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
