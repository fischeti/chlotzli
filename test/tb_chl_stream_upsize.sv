// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_upsize` with a random source and a random sink. The source numbers its items.
// Every cycle `valid_o` and `ready_o` must match a model that counts the parts taken: the output is
// offered exactly while the last part is, and the input waits only for the output then. Every
// output item must hold the next `Ratio` numbers in order, and a stalled output holds. Passes
// after `NumOut` output items.

`include "chlotzli/assertions.svh"

(* astli_test *)
module tb_chl_stream_upsize;
  (* astli_sweep = "1, 2, 5" *)
  parameter int unsigned Ratio = 1;
  /// Output items.
  parameter int unsigned NumOut = 300;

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

  logic  in_valid, in_ready, out_valid, out_ready;
  item_t in_data;
  item_t [Ratio-1:0] out_data;

  chl_stream_upsize #(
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

  // Items taken at the input.
  int unsigned sent;

  // Source: numbered items, with random gaps.
  chl_tb_stream_source #(
    .data_t  (item_t),
    .NumItems(Ratio * NumOut)
  ) i_source (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .valid_percent_i(75),
    .data_i         (item_t'(sent)),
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

  // A stalled output holds.
  `CHL_ASSERT_STREAM(out, out_valid, out_ready, out_data, clk, rst_n)

  // Parts taken towards the current output item, and output items taken.
  int unsigned parts, received;
  logic        last, expected_valid, expected_ready;

  initial begin
    parts    = 0;
    received = 0;
    done     = 1'b0;
    @(posedge rst_n);
    while (received < NumOut) begin
      @(posedge clk);
      last           = (parts == Ratio - 1);
      expected_valid = in_valid && last;
      expected_ready = !last || out_ready;
      if (out_valid != expected_valid) begin
        $fatal(1, "Ratio %0d: valid_o %0b with %0d parts held, valid_i %0b", Ratio, out_valid,
               parts, in_valid);
      end
      if (in_ready != expected_ready) begin
        $fatal(1, "Ratio %0d: ready_o %0b with %0d parts held, ready_i %0b", Ratio, in_ready, parts,
               out_ready);
      end
      if (out_valid && out_ready) begin
        for (int unsigned k = 0; k < Ratio; k++) begin
          if (out_data[k] != item_t'(received * Ratio + k)) begin
            $fatal(1, "Ratio %0d: output item %0d part %0d is %0d, expected %0d", Ratio, received,
                   k, out_data[k], received * Ratio + k);
          end
        end
        received++;
      end
      if (in_valid && in_ready) parts = last ? 0 : parts + 1;
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
