// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_rst_sync` with a reset that rises and falls at random times between clock edges, held
// for random spans from a fraction of a cycle to many cycles. `rst_no` must fall as soon as
// `rst_ni` does, must not rise before a clock edge, and must rise exactly at the `Stages`-th edge
// after `rst_ni` rose. Passes after `NumPulses` reset pulses.
// Rising clock edges fall at 5, 15, 25 and so on.

(* astli_test *)
module tb_chl_rst_sync;
  (* astli_sweep = "2, 3, 4" *)
  parameter int unsigned Stages = 2;
  parameter int unsigned NumPulses = 300;

  logic clk, done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  logic rst_n, rst_out_n;

  chl_rst_sync #(
    .Stages(Stages)
  ) i_dut (
    .clk_i (clk),
    .rst_ni(rst_n),
    .rst_no(rst_out_n)
  );

  // Waits 1 to `max_units` time units, then on past any rising edge (at 5, 15, 25 and so on) and
  // the check 1 unit after it, so a reset change never meets either.
  task automatic wait_between_edges(int unsigned max_units);
    repeat ($urandom_range(max_units, 1)) #1;
    while ((($time % 10) == 5) || (($time % 10) == 6)) #1;
  endtask

  // Reset: short and long pulses, short and long gaps.
  initial begin
    done  = 1'b0;
    rst_n = 1'b0;
    wait_between_edges(30);
    for (int unsigned n = 0; n < NumPulses; n++) begin
      rst_n = 1'b1;
      wait_between_edges((n % 2 == 0) ? 20 * Stages : 30);
      rst_n = 1'b0;
      #1;
      if (rst_out_n) $fatal(1, "Stages %0d: rst_no still high after rst_n fell", Stages);
      wait_between_edges((n % 3 == 0) ? 4 : 30);
    end
    rst_n = 1'b1;
    repeat (Stages + 2) @(posedge clk);
    done = 1'b1;
  end

  // Model: clock edges since `rst_n` last rose. A reset, even one that starts and ends between
  // two edges, starts the count again; reset changes and clock edges never meet. Between edges
  // `rst_no` may only fall, and only with `rst_n`.
  int unsigned edges;

  initial begin
    edges = 0;
    forever begin
      @(posedge clk or negedge rst_n);
      edges = rst_n ? edges + 1 : 0;
      #1;
      if (rst_out_n != (rst_n && (edges >= Stages))) begin
        $fatal(1, "Stages %0d: rst_no %0b, %0d edges after the release", Stages, rst_out_n, edges);
      end
    end
  end

  initial begin
    forever begin
      @(posedge rst_out_n);
      if ($time % 10 != 5) begin
        $fatal(1, "Stages %0d: rst_no rose at %0t, not at a clock edge", Stages, $time);
      end
    end
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
