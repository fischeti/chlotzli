// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Clock inverter: `clk_o` is `clk_i` inverted, such as for logic on the falling edge.
//
// A technology cell: this is its behaviour, which a technology replaces with its own clock
// inverter through an astli override. A replacement keeps the ports and the behaviour.

module chl_tech_clk_inv (
  input  logic clk_i,
  output logic clk_o
);
  assign clk_o = ~clk_i;
endmodule
