// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_counter` driven with random inputs every cycle, against a model that counts in plain
// integers. Steps are 1 half of the time and random otherwise, so the count both walks through
// every value of narrow counters and wraps often. The count must start at `ResetValue`, and in
// every cycle `q_o` and `overflow_o` must match the model. Passes after `NumCycles` cycles. Each
// width has its own reset value, one of them zero.

(* astli_test *)
module tb_chl_counter;
  (* astli_sweep = "1, 2, 3, 8, 16" *)
  parameter int unsigned Width = 1;
  parameter int unsigned NumCycles = 5000;

  function automatic int unsigned reset_value(int unsigned width);
    case (width)
      1: return 1;
      2: return 2;
      3: return 5;
      8: return 165;
      default: return 0;
    endcase
  endfunction

  localparam int unsigned ResetValue = reset_value(Width);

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

  localparam int Range = 2 ** Width;

  typedef logic [Width-1:0] count_t;

  logic   clear, load, en, down, overflow;
  count_t d, step, q;

  chl_counter #(
    .Width     (Width),
    .ResetValue(count_t'(ResetValue))
  ) i_dut (
    .clk_i     (clk),
    .rst_ni    (rst_n),
    .clear_i   (clear),
    .load_i    (load),
    .d_i       (d),
    .en_i      (en),
    .down_i    (down),
    .step_i    (step),
    .q_o       (q),
    .overflow_o(overflow)
  );

  // The model's count, and what the next one and `overflow_o` must be for this cycle's inputs.
  int   count, moved;
  logic expected_overflow;

  initial begin
    clear = 1'b0;
    load  = 1'b0;
    en    = 1'b0;
    down  = 1'b0;
    d     = '0;
    step  = '0;
    count = int'(count_t'(ResetValue));
    done  = 1'b0;
    @(posedge rst_n);
    for (int unsigned c = 0; c < NumCycles; c++) begin
      @(negedge clk);
      clear = ($urandom_range(15) == 0);
      load  = ($urandom_range(7) == 0);
      en    = ($urandom_range(3) != 0);
      down  = 1'($urandom_range(1));
      d     = count_t'($urandom);
      step  = ($urandom_range(1) == 0) ? count_t'(1) : count_t'($urandom);
      #1;
      if (int'(q) != count) begin
        $fatal(1, "Width %0d: count %0d, expected %0d", Width, q, count);
      end
      moved             = down ? (count - int'(step)) : (count + int'(step));
      expected_overflow = en && !load && !clear && ((moved < 0) || (moved >= Range));
      if (overflow != expected_overflow) begin
        $fatal(1, "Width %0d: overflow_o %0b, expected %0b (count %0d, %s %0d)", Width, overflow,
               expected_overflow, count, down ? "down" : "up", step);
      end
      if (clear) count = int'(count_t'(ResetValue));
      else if (load) count = int'(d);
      else if (en) count = (moved + Range) % Range;
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
