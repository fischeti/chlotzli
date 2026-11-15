// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_credit_counter` with random takes and gives of any size the count allows, including
// credits taken in the cycle they come back, against a model. In every cycle `credits_o`,
// `empty_o` and `full_o` must match it; the count starts full. Raises `done_o` after `NumCycles`
// cycles.

module chl_credit_counter_bench #(
  parameter int unsigned NumCredits,
  parameter int unsigned NumCycles = 5000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  localparam int unsigned CountWidth = chl_pkg::count_width(NumCredits);

  typedef logic [CountWidth-1:0] count_t;

  count_t take, give, credits;
  logic   empty, full;

  chl_credit_counter #(
    .NumCredits(NumCredits)
  ) i_dut (
    .clk_i    (clk_i),
    .rst_ni   (rst_ni),
    .take_i   (take),
    .give_i   (give),
    .credits_o(credits),
    .empty_o  (empty),
    .full_o   (full)
  );

  int unsigned held;

  initial begin
    take   = '0;
    give   = '0;
    held   = NumCredits;
    done_o = 1'b0;
    @(posedge rst_ni);
    for (int unsigned c = 0; c < NumCycles; c++) begin
      @(negedge clk_i);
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
    done_o = 1'b1;
  end
endmodule
