// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_cut` under random stalls on both sides. Every item sent must come out once, in order;
// `valid` must hold until accepted, with its data stable. Raises `done_o` after `NumItems` items.

module chl_cut_bench #(
  parameter chl_pkg::cut_impl_e Impl     = chl_pkg::CutElastic,
  parameter int unsigned        NumItems = 2000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] data_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  data_t in_data, out_data;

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

  // Source: offer item `sent` with random gaps; hold it until accepted.
  // The handshake is sampled at the clock edge, then the next item is driven at the falling edge.
  int unsigned sent;
  logic        accepted;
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
        in_valid = (sent < NumItems) && ($urandom_range(3) != 0);
        in_data  = data_t'(sent);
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

  // Check order, and that a stalled output holds.
  int unsigned received;
  logic        stalled;
  data_t       stalled_data;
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
