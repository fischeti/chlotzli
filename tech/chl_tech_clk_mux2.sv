// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Clock multiplexer: `clk_o` is `clk1_i` while `sel_i` is high and `clk0_i` while it is low. It
// switches as soon as `sel_i` changes and can cut a phase of either clock short, so change `sel_i`
// only while neither clock can glitch the output, such as while both are stopped low.
//
// A technology cell: this is its behaviour, which a technology replaces with its own clock
// multiplexer through an astli override. A replacement keeps the ports and the behaviour.

module chl_tech_clk_mux2 (
  input  logic clk0_i,
  input  logic clk1_i,
  /// Picks `clk1_i` when high, `clk0_i` when low.
  input  logic sel_i,
  output logic clk_o
);
  assign clk_o = sel_i ? clk1_i : clk0_i;
endmodule
