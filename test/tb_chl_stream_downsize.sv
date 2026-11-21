// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_downsize` with a random source and a random sink. The source's items hold the
// next `Ratio` numbers. Every cycle `valid_o`, `ready_o` and an offered `data_o` must match a
// model that counts the parts sent: the output is offered whenever the input is, with the next
// part, and the input is taken only with its last part. The output items must be the numbers in
// order. Passes after `NumIn` input items.

(* astli_test *)
module tb_chl_stream_downsize;
  (* astli_sweep = "1, 2, 5" *)
  parameter int unsigned Ratio = 1;
  /// Input items.
  parameter int unsigned NumIn = 300;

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

  typedef logic [15:0] item_t;
  typedef item_t [Ratio-1:0] in_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  in_t   in_data;
  item_t out_data;

  chl_stream_downsize #(
    .data_t(item_t),
    .Ratio (Ratio)
  ) i_dut (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .valid_i(in_valid),
    .ready_o(in_ready),
    .data_i (in_data),
    .valid_o(out_valid),
    .ready_i(out_ready),
    .data_o (out_data)
  );

  // The parts of the next input item, numbered on from the last one's.
  int unsigned sent;
  in_t         next_in;

  always_comb begin
    for (int unsigned k = 0; k < Ratio; k++) next_in[k] = item_t'(sent * Ratio + k);
  end

  // Source: numbered items, with random gaps.
  chl_tb_stream_source #(
    .data_t  (in_t),
    .NumItems(NumIn)
  ) i_source (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .valid_percent_i(75),
    .data_i         (next_in),
    .valid_o        (in_valid),
    .ready_i        (in_ready),
    .data_o         (in_data),
    .count_o        (sent)
  );

  // Sink: random back-pressure.
  chl_tb_stream_sink i_sink (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .ready_percent_i(75),
    .valid_i        (out_valid),
    .ready_o        (out_ready),
    .count_o        ()
  );

  // Parts of the current input item sent, and output items taken.
  int unsigned parts, received;
  logic        last, expected_ready;

  initial begin
    parts    = 0;
    received = 0;
    done     = 1'b0;
    @(posedge rst_n);
    while (received < Ratio * NumIn) begin
      @(posedge clk);
      last           = (parts == Ratio - 1);
      expected_ready = out_ready && last;
      if (out_valid != in_valid) begin
        $fatal(1, "Ratio %0d: valid_o %0b for valid_i %0b", Ratio, out_valid, in_valid);
      end
      if (in_ready != expected_ready) begin
        $fatal(1, "Ratio %0d: ready_o %0b with %0d parts sent, ready_i %0b", Ratio, in_ready, parts,
               out_ready);
      end
      if (out_valid && (out_data != in_data[parts])) begin
        $fatal(1, "Ratio %0d: data_o %0d, expected part %0d, %0d", Ratio, out_data, parts,
               in_data[parts]);
      end
      if (out_valid && out_ready) begin
        if (out_data != item_t'(received)) begin
          $fatal(1, "Ratio %0d: output item %0d is %0d", Ratio, received, out_data);
        end
        received++;
        parts = last ? 0 : parts + 1;
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
