// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_credit_counter` with random takes and gives of any size the count allows, including
// credits taken in the cycle they come back, against a model. In every cycle `credits_o`,
// `empty_o` and `full_o` must match it; the count starts full. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_credit_counter;
  (* astli_sweep = "1, 2, 3, 5, 8, 16" *)
  parameter int unsigned NumCredits = 1;
  parameter int unsigned NumCycles = 5000;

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

  localparam int unsigned CountWidth = chl_pkg::count_width(NumCredits);

  typedef logic [CountWidth-1:0] count_t;

  count_t take, give, credits;
  logic   empty, full;

  chl_credit_counter #(
    .NumCredits(NumCredits)
  ) i_dut (
    .clk_i    (clk),
    .rst_ni   (rst_n),
    .take_i   (take),
    .give_i   (give),
    .credits_o(credits),
    .empty_o  (empty),
    .full_o   (full)
  );

  int unsigned held;

  initial begin
    take = '0;
    give = '0;
    held = NumCredits;
    done = 1'b0;
    @(posedge rst_n);
    for (int unsigned c = 0; c < NumCycles; c++) begin
      @(negedge clk);
      if ((int'(credits) != held) || (empty != (held == 0)) || (full != (held == NumCredits))) begin
        $fatal(1, "NumCredits %0d: cycle %0d: credits %0d empty %0b full %0b, expected %0d",
               NumCredits, c, credits, empty, full, held);
      end
      // Give back some of those out, often one; then take some of those held or back, often one.
      give = count_t'(($urandom_range(1) == 0) ? ((held < NumCredits) ? 1 : 0) :
                      $urandom_range(NumCredits - held));
      take = count_t'(($urandom_range(1) == 0) ? ((held + give > 0) ? 1 : 0) :
                      $urandom_range(held + give));
      held = held + give - take;
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
