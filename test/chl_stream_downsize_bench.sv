// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_downsize` with a random source and a random sink. The source's items hold the
// next `Ratio` numbers. Every cycle `valid_o`, `ready_o` and an offered `data_o` must match a
// model that counts the parts sent: the output is offered whenever the input is, with the next
// part, and the input is taken only with its last part. The output items must be the numbers in
// order. Raises `done_o` after `NumIn` input items.

module chl_stream_downsize_bench #(
  parameter int unsigned Ratio,
  /// Input items.
  parameter int unsigned NumIn = 300
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] item_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  item_t in_data[Ratio];
  item_t out_data;

  chl_stream_downsize #(
    .data_t(item_t),
    .Ratio (Ratio)
  ) i_dut (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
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
    for (int unsigned k = 0; k < Ratio; k++) in_data[k] = '0;
    @(posedge rst_ni);
    while (sent < NumIn) begin
      @(posedge clk_i);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk_i);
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
      @(negedge clk_i);
      out_ready = ($urandom_range(3) != 0);
    end
  end

  // Parts of the current input item sent, and output items taken.
  int unsigned parts, received;
  logic        last, expected_ready;

  initial begin
    parts    = 0;
    received = 0;
    done_o   = 1'b0;
    @(posedge rst_ni);
    while (received < Ratio * NumIn) begin
      @(posedge clk_i);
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
    done_o = 1'b1;
  end
endmodule
