// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Simulation checks for `chl_credit_counter`, bound into every instance: no cycle takes more
// credits than are held and come back, and none brings back more than are out. The first means a
// sender ignored its count; the second, a receiver with fewer slots than `NumCredits` or a credit
// that was doubled.

`include "chlotzli/assertions.svh"

module chl_credit_counter_checks #(
  parameter int unsigned NumCredits
) (
  input logic clk_i,
  input logic rst_ni,
  input logic [chl_pkg::count_width(NumCredits)-1:0] take_i,
  input logic [chl_pkg::count_width(NumCredits)-1:0] give_i,
  input logic [chl_pkg::count_width(NumCredits)-1:0] credits_i
);
  `CHL_ASSERT(no_overdraw, int'(take_i) <= int'(credits_i) + int'(give_i),
              "take_i used more credits than were held or came back")
  `CHL_ASSERT(no_excess, int'(credits_i) + int'(give_i) - int'(take_i) <= int'(NumCredits),
              "give_i brought back more credits than were out")
endmodule

bind chl_credit_counter chl_credit_counter_checks #(
  .NumCredits(NumCredits)
) i_checks (
  .clk_i    (clk_i),
  .rst_ni   (rst_ni),
  .take_i   (take_i),
  .give_i   (give_i),
  .credits_i(credits_o)
);
