// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_popcount` against a reference loop: every input when `Width` is at most 12 bits;
// otherwise zero, all ones, each one-hot, each with one bit clear, and `NumRandom` random inputs,
// half of them sparse. Powers of two and odd widths.
//
// The reference and the stimulus are functions, so the timed loop stays small: Verilator turns
// timed processes into coroutines, which compile slowly when large.

(* astli_test *)
module tb_chl_popcount;
  (* astli_sweep = "1, 2, 3, 5, 8, 11, 12, 37, 64, 100" *)
  parameter int unsigned Width = 1;
  parameter int unsigned NumRandom = 20000;

  logic done;

  localparam int unsigned CountWidth = chl_pkg::count_width(Width);
  localparam bit          Exhaustive = (Width <= 12);
  localparam int unsigned NumTests   = Exhaustive ? (1 << Width) : (2 + 2 * Width + NumRandom);

  logic [Width-1:0]      in;
  logic [CountWidth-1:0] count;

  chl_popcount #(
    .Width(Width)
  ) i_dut (
    .in_i   (in),
    .count_o(count)
  );

  function automatic logic [CountWidth-1:0] count_ref(logic [Width-1:0] value);
    int unsigned ones = 0;
    for (int unsigned i = 0; i < Width; i++) ones += int'(value[i]);
    return CountWidth'(ones);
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
    if (Exhaustive) return Width'(n);
    if (n == 0) return '0;
    if (n == 1) return '1;
    if (n < 2 + Width) return Width'(1) << (n - 2);
    if (n < 2 + 2 * Width) return ~(Width'(1) << (n - 2 - Width));
    return random_value(n % 2 == 1);
  endfunction

  initial begin
    logic [CountWidth-1:0] expected;
    done = 1'b0;
    for (int unsigned n = 0; n < NumTests; n++) begin
      in       = stimulus(n);
      expected = count_ref(in);
      #1;
      if (count !== expected) begin
        $fatal(1, "Width %0d: in %b: count %0d, expected %0d", Width, in, count, expected);
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
