// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Random-stall testbench for `chl_spill_reg`: every item sent must come out once, in order.

module tb_chl_spill_reg;
  localparam int unsigned NumItems = 1000;

  typedef logic [15:0] data_t;

  logic  clk, rst_n;
  logic  in_valid, in_ready, out_valid, out_ready;
  data_t in_data, out_data;

  chl_spill_reg #(
    .data_t(data_t)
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

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end

  // Source: offer item `sent` with random gaps; hold it until accepted.
  int unsigned sent, received;
  initial begin
    sent     = 0;
    in_valid = 1'b0;
    in_data  = '0;
    @(posedge rst_n);
    while (sent < NumItems) begin
      @(negedge clk);
      if (!in_valid || in_ready) begin
        if (in_valid) sent++;
        in_valid = (sent < NumItems) && ($urandom_range(3) != 0);
        in_data  = data_t'(sent);
      end
    end
  end

  // Sink: random back-pressure; check order.
  initial begin
    out_ready = 1'b0;
    forever begin
      @(negedge clk);
      out_ready = ($urandom_range(3) != 0);
    end
  end

  initial begin
    received = 0;
    @(posedge rst_n);
    while (received < NumItems) begin
      @(posedge clk);
      if (out_valid && out_ready) begin
        if (out_data != data_t'(received)) begin
          $fatal(1, "item %0d: got %0d", received, out_data);
        end
        received++;
      end
    end
    $display("PASS: %0d items at %0t", received, $time);
    $finish;
  end
endmodule
