// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_cut`, first at full rate, then under random stalls on both sides. Every item sent must
// come out once, in order; `valid` must hold until accepted, with its data stable. At full rate,
// `ready_o` must never drop. Passes after `NumItems` items,
// for each implementation.

`include "chlotzli/assertions.svh"

(* astli_test *)
module tb_chl_cut;
  (* astli_sweep *)
  parameter chl_pkg::cut_impl_e Impl = chl_pkg::CutElastic;
  parameter int unsigned NumItems = 2000;
  /// Items sent back to back into a sink that is always ready, before the random phase.
  parameter int unsigned NumBurst = 200;

  logic clk, rst_n, done;

  chl_tb_clk_rst i_clk_rst (
    .clk_o (clk),
    .rst_no(rst_n)
  );

  typedef logic [15:0] data_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  data_t in_data, out_data;

  // Items taken at the input and at the output, which the source and sink count.
  int unsigned sent, received;

  chl_cut #(
    .data_t(data_t),
    .Impl  (Impl)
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

  // Source: numbered items, back to back during the burst, with random gaps after it.
  chl_tb_stream_source #(
    .data_t  (data_t),
    .NumItems(NumItems)
  ) i_source (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .valid_percent_i((sent < NumBurst) ? 100 : 75),
    .data_i         (data_t'(sent)),
    .valid_o        (in_valid),
    .ready_i        (in_ready),
    .data_o         (in_data),
    .count_o        (sent)
  );

  // Sink: always ready during the burst, random back-pressure after it.
  chl_tb_stream_sink i_sink (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .ready_percent_i((received < NumBurst) ? 100 : 75),
    .valid_i        (out_valid),
    .ready_o        (out_ready),
    .count_o        (received)
  );

  // Full throughput: while the sink takes every item, the cut must take one every cycle.
  initial begin
    @(posedge rst_n);
    forever begin
      @(posedge clk);
      if (in_valid && !in_ready && (sent < NumBurst)) begin
        $fatal(1, "impl %0d: ready dropped at full rate, item %0d", Impl, sent);
      end
    end
  end

  // A stalled output holds.
  `CHL_ASSERT_STREAM(out, out_valid, out_ready, out_data, clk, rst_n)

  // Every item comes out once, in order.
  chl_tb_stream_scoreboard #(
    .data_t(data_t)
  ) i_scoreboard (
    .clk_i      (clk),
    .rst_ni     (rst_n),
    .in_valid_i (in_valid),
    .in_ready_i (in_ready),
    .in_data_i  (in_data),
    .out_valid_i(out_valid),
    .out_ready_i(out_ready),
    .out_data_i (out_data),
    .out_idx_i  ('0),
    .count_o    ()
  );

  assign done = (received == NumItems);

  initial begin
    wait (done);
    $finish;
  end
endmodule
