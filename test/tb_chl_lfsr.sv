// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_lfsr` with the default taps. The state must start at the reset value. Then it steps in
// every cycle: up to `MaxFullWidth` bits, for the whole period, where it must visit every state but
// zero exactly once and return to the reset value after `2^Width - 1` steps; wider, for
// `NumSteps` steps, where it must match a model and never be zero. Then `en_i` and `load_i` are
// random, with random nonzero values to load, and the state must match the model in every cycle.
// Passes after that. Widths 2 to 18 run their whole period; a few wider ones, up to 64, run part of
// it. The reset value is 1 for every other width, a pattern with low bits set for the rest.

(* astli_test *)
module tb_chl_lfsr;
  (* astli_sweep = "2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 24, 31, 32, 48, 64" *)
  parameter int unsigned Width = 2;
  parameter int unsigned MaxFullWidth = 18;
  parameter int unsigned NumSteps     = 5000;
  parameter int unsigned NumRandom    = 3000;

  function automatic bit pattern_reset(int unsigned width);
    case (width)
      3, 5, 7, 9, 11, 13, 15, 17, 24, 32, 64: return 1'b1;
      default: return 1'b0;
    endcase
  endfunction

  /// Reset value, cut to `Width` bits; must not be zero there.
  localparam logic [63:0] ResetValue = pattern_reset(Width) ? 64'ha5a5_5a5a_dead_beef : 64'h1;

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

  typedef logic [Width-1:0] state_t;

  localparam state_t          Taps   = state_t'(chl_pkg::lfsr_taps(Width));
  localparam state_t          Reset  = state_t'(ResetValue);
  localparam logic            Full   = (Width <= MaxFullWidth);
  localparam longint unsigned Period = (64'(1) << Width) - 64'(1);

  logic   en, load;
  state_t d, q;

  chl_lfsr #(
    .Width     (Width),
    .ResetValue(Reset)
  ) i_dut (
    .clk_i (clk),
    .rst_ni(rst_n),
    .en_i  (en),
    .load_i(load),
    .d_i   (d),
    .q_o   (q)
  );

  // One step of the model: multiplication by `x^-1` modulo the polynomial.
  function automatic state_t step(state_t s);
    return s[0] ? ((s >> 1) ^ Taps) : (s >> 1);
  endfunction

  function automatic state_t random_nonzero();
    state_t r = state_t'({$urandom, $urandom});
    return (r == '0) ? state_t'(1) : r;
  endfunction

  state_t          expected;
  longint unsigned steps;
  bit visited[];

  initial begin
    en       = 1'b0;
    load     = 1'b0;
    d        = '0;
    expected = Reset;
    done     = 1'b0;
    if (Full) visited = new[64'(1)<<Width];
    @(posedge rst_n);

    // Free-running: the whole period if it is short enough.
    steps = Full ? Period : longint'(NumSteps);
    for (longint unsigned s = 0; s <= steps; s++) begin
      @(negedge clk);
      if (q != expected) begin
        $fatal(1, "Width %0d: step %0d: state %0h, expected %0h", Width, s, q, expected);
      end
      if (q == '0) $fatal(1, "Width %0d: step %0d: state is zero", Width, s);
      if (Full && (s < Period)) begin
        if (visited[q]) $fatal(1, "Width %0d: state %0h repeats after %0d steps", Width, q, s);
        visited[q] = 1'b1;
      end
      if (Full && (s == Period) && (q != Reset)) begin
        $fatal(1, "Width %0d: state %0h after the period, expected %0h", Width, q, Reset);
      end
      if (s < steps) begin
        en       = 1'b1;
        expected = step(expected);
      end
    end

    // Random enables and loads, set at the same negedge as the last check.
    for (int unsigned c = 0; c < NumRandom; c++) begin
      en   = ($urandom_range(3) != 0);
      load = ($urandom_range(15) == 0);
      d    = random_nonzero();
      if (load) expected = d;
      else if (en) expected = step(expected);
      @(negedge clk);
      if (q != expected) begin
        $fatal(1, "Width %0d: cycle %0d: state %0h, expected %0h", Width, c, q, expected);
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
