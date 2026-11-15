// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_sync` with a random input that changes between clock edges. `q_o` must show the input
// sampled `Stages` edges earlier, and `ResetValue` while in reset, including a reset in the middle
// of the run. Passes after `NumCycles` cycles, for
// either reset value.

(* astli_test *)
module tb_chl_sync;
  (* astli_sweep = "2, 3, 4" *)
  parameter int unsigned Stages = 2;
  (* astli_sweep *)
  parameter logic ResetValue = 1'b0;
  parameter int unsigned NumCycles = 2000;

  logic clk, done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  logic rst_n, d, q;

  chl_sync #(
    .Stages    (Stages),
    .ResetValue(ResetValue)
  ) i_dut (
    .clk_i (clk),
    .rst_ni(rst_n),
    .d_i   (d),
    .q_o   (q)
  );

  // Input: random, changed at the falling edge. Reset at the start and once in the middle.
  initial begin
    rst_n = 1'b0;
    d     = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    for (int unsigned n = 0; n < NumCycles; n++) begin
      @(negedge clk);
      d = ($urandom_range(1) == 0);
      if (n == NumCycles / 2) rst_n = 1'b0;
      if (n == NumCycles / 2 + 3) rst_n = 1'b1;
      #1;
      if (!rst_n && (q != ResetValue)) begin
        $fatal(1, "Stages %0d: q_o %0b in reset, expected %0b", Stages, q, ResetValue);
      end
    end
  end

  // Model: the input as sampled at the last `Stages` edges, newest first.
  logic [Stages-1:0] sampled;

  initial begin
    done = 1'b0;
    repeat (NumCycles + 2) begin
      @(posedge clk);
      if (!rst_n) begin
        sampled = {Stages{ResetValue}};
      end else begin
        if (q != sampled[Stages-1]) begin
          $fatal(1, "Stages %0d: q_o %0b, expected %0b", Stages, q, sampled[Stages-1]);
        end
        sampled = {sampled[Stages-2:0], d};
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
