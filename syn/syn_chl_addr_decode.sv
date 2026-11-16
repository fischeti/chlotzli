// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Synthesis top for `chl_addr_decode`, for `just synth`: a 32-bit map with aligned and unaligned
// rules, out of order, with gaps.

module syn_chl_addr_decode (
  input  logic [31:0] addr_i,
  output logic        hit_o,
  output logic [4:0]  match_o,
  output logic [2:0]  idx_o
);
  chl_addr_decode #(
    .AddrWidth(32),
    .NumRules (5),
    .FirstAddr({32'h8000_0000, 32'h0300_0000, 32'h0200_1000, 32'h0200_0000, 32'h0000_0000}),
    .LastAddr ({32'hffff_ffff, 32'h0300_0fff, 32'h0200_1233, 32'h0200_0fff, 32'h0001_ffff})
  ) i_addr_decode (
    .addr_i (addr_i),
    .hit_o  (hit_o),
    .match_o(match_o),
    .idx_o  (idx_o)
  );
endmodule
