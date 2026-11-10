// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_cut`, first at full rate, then under random stalls on both sides. Every item sent must
// come out once, in order; `valid` must hold until accepted, with its data stable. At full rate,
// `ready_o` must never drop. Raises `done_o` after `NumItems` items.

module chl_cut_bench #(
  parameter chl_pkg::cut_impl_e Impl     = chl_pkg::CutElastic,
  parameter int unsigned        NumItems = 2000,
  /// Items sent back to back into a sink that is always ready, before the random phase.
  parameter int unsigned        NumBurst = 200
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] data_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  data_t in_data, out_data;

  // Items accepted at the input and handed on at the output.
  int unsigned sent, received;

  chl_cut #(
    .data_t(data_t),
    .Impl  (Impl)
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

  // Source: offer item `sent`, with random gaps after the burst; hold it until accepted.
  // The handshake is sampled at the clock edge, then the next item is driven at the falling edge.
  logic accepted;
  initial begin
    sent     = 0;
    in_valid = 1'b0;
    in_data  = '0;
    @(posedge rst_ni);
    while (sent < NumItems) begin
      @(posedge clk_i);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk_i);
      if (!in_valid || accepted) begin
        in_valid = (sent < NumItems) && ((sent < NumBurst) || ($urandom_range(3) != 0));
        in_data  = data_t'(sent);
      end
    end
  end

  // Sink: always ready during the burst, random back-pressure after it.
  initial begin
    out_ready = 1'b0;
    forever begin
      @(negedge clk_i);
      out_ready = (received < NumBurst) || ($urandom_range(3) != 0);
    end
  end

  // Full throughput: while the sink takes every item, the cut must take one every cycle.
  initial begin
    @(posedge rst_ni);
    forever begin
      @(posedge clk_i);
      if (in_valid && !in_ready && (sent < NumBurst)) begin
        $fatal(1, "impl %0d: ready dropped at full rate, item %0d", Impl, sent);
      end
    end
  end

  // Check order, and that a stalled output holds.
  logic  stalled;
  data_t stalled_data;
  initial begin
    received = 0;
    stalled  = 1'b0;
    done_o   = 1'b0;
    @(posedge rst_ni);
    while (received < NumItems) begin
      @(posedge clk_i);
      if (stalled && (!out_valid || (out_data != stalled_data))) begin
        $fatal(1, "impl %0d: output changed while stalled", Impl);
      end
      if (out_valid && out_ready) begin
        if (out_data != data_t'(received)) begin
          $fatal(1, "impl %0d: item %0d: got %0d", Impl, received, out_data);
        end
        received++;
      end
      stalled      = out_valid && !out_ready;
      stalled_data = out_data;
    end
    done_o = 1'b1;
  end
endmodule
