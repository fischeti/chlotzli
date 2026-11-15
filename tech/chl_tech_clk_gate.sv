// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Clock gate: `clk_o` follows `clk_i` while enabled and stays low otherwise. The enable, `en_i` or
// `test_en_i`, is taken while `clk_i` is low and held while it is high, so `clk_o` only ever
// starts and stops with a whole high phase of `clk_i`, however the enable changes. An enable from a
// flop on the rising edge of `clk_i` takes effect at the next rising edge, as a load enable would.
//
// `test_en_i` holds the clock on for scan test; tie it low where there is none.
//
// A technology cell: this is its behaviour, which a technology replaces with its own clock gate
// through an astli override. A replacement keeps the ports and the behaviour.

module chl_tech_clk_gate (
  input  logic clk_i,
  /// Enable, taken while `clk_i` is low.
  input  logic en_i,
  /// Enable for scan test, taken as `en_i` is.
  input  logic test_en_i,
  /// `clk_i` while enabled, low otherwise.
  output logic clk_o
);
  logic en_d, en_q;

  assign en_d = en_i | test_en_i;

  // Transparent while `clk_i` is low; holds the enable through the high phase. `chl_latch` tells
  // `just synth` that the latch is meant.
  (* chl_latch *)
  always_latch begin
    if (!clk_i) begin
      en_q = en_d;
    end
  end

  assign clk_o = clk_i & en_q;
endmodule
