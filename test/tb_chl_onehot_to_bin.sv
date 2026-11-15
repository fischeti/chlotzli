// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_onehot_to_bin`: zero must give position 0 and every one-hot input its position. Then
// `NumRandom` inputs with several bits set, half of them sparse, must give the bitwise OR of their
// positions, as the cell documents. Powers of two and odd widths.
//
// The reference and the stimulus are functions, so the timed loop stays small: Verilator turns
// timed processes into coroutines, which compile slowly when large.

(* astli_test *)
module tb_chl_onehot_to_bin;
  (* astli_sweep = "1, 2, 3, 4, 5, 8, 13, 32, 37, 64, 100" *)
  parameter int unsigned Width = 1;
  parameter int unsigned NumRandom = 5000;

  logic done;

  localparam int unsigned IdxWidth = chl_pkg::idx_width(Width);
  localparam int unsigned NumTests = 1 + Width + NumRandom;

  logic [Width-1:0]    in;
  logic [IdxWidth-1:0] idx;

  chl_onehot_to_bin #(
    .Width(Width)
  ) i_dut (
    .in_i (in),
    .idx_o(idx)
  );

  // Bitwise OR of the positions of the set bits: the position itself for a one-hot value.
  function automatic logic [IdxWidth-1:0] idx_ref(logic [Width-1:0] value);
    logic [IdxWidth-1:0] r = '0;
    for (int unsigned i = 0; i < Width; i++) if (value[i]) r |= IdxWidth'(i);
    return r;
  endfunction

  function automatic logic [Width-1:0] random_value(bit sparse);
    logic [Width+31:0] value;
    for (int unsigned w = 0; w < Width; w += 32) begin
      value[w +: 32] = sparse ? ($urandom() & $urandom() & $urandom()) : $urandom();
    end
    return value[Width-1:0];
  endfunction

  // Test `n`.
  function automatic logic [Width-1:0] stimulus(int unsigned n);
    if (n == 0) return '0;
    if (n < 1 + Width) return Width'(1) << (n - 1);
    return random_value(n % 2 == 1);
  endfunction

  initial begin
    logic [IdxWidth-1:0] expected;
    done = 1'b0;
    for (int unsigned n = 0; n < NumTests; n++) begin
      in       = stimulus(n);
      expected = idx_ref(in);
      #1;
      if (idx !== expected) begin
        $fatal(1, "Width %0d: in %b: idx %0d, expected %0d", Width, in, idx, expected);
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
