// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Clock buffer: `clk_o` is `clk_i`. It does nothing logically, but gives the clock network a cell
// that synthesis keeps, such as a point to define a generated clock on or to split a clock net at.
//
// A technology cell: this is its behaviour, which a technology replaces with its own clock buffer
// through an astli override. A replacement keeps the ports and the behaviour.

module chl_tech_clk_buf (
  input  logic clk_i,
  output logic clk_o
);
  assign clk_o = clk_i;
endmodule
