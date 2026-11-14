// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_upsize` with a random source and a random sink. The source numbers its items.
// Every cycle `valid_o` and `ready_o` must match a model that counts the parts taken: the output is
// offered exactly while the last part is, and the input waits only for the output then. Every
// output item must hold the next `Ratio` numbers in order, and a stalled output holds. Raises
// `done_o` after `NumOut` output items.

module chl_stream_upsize_bench #(
  parameter int unsigned Ratio,
  /// Output items.
  parameter int unsigned NumOut = 300
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] item_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  item_t in_data;
  item_t [Ratio-1:0] out_data;

  chl_stream_upsize #(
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

  // Source: offer the next numbered item, with random gaps; hold it until accepted.
  int unsigned sent;
  logic        accepted;
  initial begin
    sent     = 0;
    in_valid = 1'b0;
    in_data  = '0;
    @(posedge rst_ni);
    while (sent < Ratio * NumOut) begin
      @(posedge clk_i);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk_i);
      if (!in_valid || accepted) begin
        in_valid = (sent < Ratio * NumOut) && ($urandom_range(3) != 0);
        in_data  = item_t'(sent);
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

  // Parts taken towards the current output item, output items taken, and the last cycle's output.
  int unsigned parts, received;
  logic        last, expected_valid, expected_ready, stalled;
  item_t [Ratio-1:0] stalled_data;

  initial begin
    parts    = 0;
    received = 0;
    stalled  = 1'b0;
    done_o   = 1'b0;
    @(posedge rst_ni);
    while (received < NumOut) begin
      @(posedge clk_i);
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
      if (stalled && (!out_valid || (out_data != stalled_data))) begin
        $fatal(1, "Ratio %0d: output changed while stalled", Ratio);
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
      stalled      = out_valid && !out_ready;
      stalled_data = out_data;
    end
    done_o = 1'b1;
  end
endmodule
