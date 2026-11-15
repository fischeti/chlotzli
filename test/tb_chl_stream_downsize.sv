// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_downsize` with a random source and a random sink. The source's items hold the
// next `Ratio` numbers. Every cycle `valid_o`, `ready_o` and an offered `data_o` must match a
// model that counts the parts sent: the output is offered whenever the input is, with the next
// part, and the input is taken only with its last part. The output items must be the numbers in
// order. Passes after `NumIn` input items.

(* astli_test *)
module tb_chl_stream_downsize;
  (* astli_sweep = "1, 2, 3, 4, 5, 8" *)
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

  logic in_valid, in_ready, out_valid, out_ready;
  item_t [Ratio-1:0] in_data;
  item_t             out_data;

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

  // Source: offer the next item, with random gaps; hold it until accepted.
  int unsigned sent;
  logic        accepted;
  initial begin
    sent     = 0;
    in_valid = 1'b0;
    in_data  = '0;
    @(posedge rst_n);
    while (sent < NumIn) begin
      @(posedge clk);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk);
      if (!in_valid || accepted) begin
        in_valid = (sent < NumIn) && ($urandom_range(3) != 0);
        for (int unsigned k = 0; k < Ratio; k++) in_data[k] = item_t'(sent * Ratio + k);
      end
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
