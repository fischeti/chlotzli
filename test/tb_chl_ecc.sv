// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// A `chl_ecc_enc` into a `chl_ecc_dec`, with chosen bits of the code word flipped between them.
// For `NumData` data words, zero, all ones and random ones: unflipped, the data must come out with
// a zero syndrome and no flag; with any one bit flipped, corrected, with `single_o` alone; with two
// bits flipped, with `double_o` alone. Every pair of bits is flipped for the first `NumPairData`
// words, `NumPairs` random pairs for the others. The code word must hold the data in its low bits,
// and the check bits must be as many as `CheckWidth`, the size the usual codes such as (39, 32)
// and (72, 64) have. Passes after that.
//
// The stimulus and the checks are functions and tasks, so the timed loop stays small: Verilator
// turns timed processes into coroutines, which compile slowly when large.

(* astli_test *)
module tb_chl_ecc;
  (* astli_sweep = "1, 2, 4, 8, 11, 16, 32, 57, 64, 128" *)
  parameter int unsigned DataWidth = 1;
  parameter int unsigned NumData     = 20;
  parameter int unsigned NumPairData = 2;
  parameter int unsigned NumPairs    = 200;

  function automatic int unsigned check_width(int unsigned width);
    case (width)
      1: return 3;
      2, 4: return 4;
      8, 11: return 5;
      16: return 6;
      32, 57: return 7;
      64: return 8;
      128: return 9;
      default: return 0;
    endcase
  endfunction

  /// Check bits a SECDED code of `DataWidth` bits needs, from a table.
  localparam int unsigned CheckWidth = check_width(DataWidth);

  logic done;

  localparam int unsigned CodeWidth = chl_pkg::ecc_code_width(DataWidth);

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [CodeWidth-1:0] code_t;

  if (chl_pkg::ecc_check_width(DataWidth) != CheckWidth) begin : gen_wrong_size
    $fatal(1, "DataWidth %0d: %0d check bits, expected %0d", DataWidth,
           chl_pkg::ecc_check_width(DataWidth), CheckWidth);
  end

  data_t data, data_out;
  code_t code, flip;
  logic [CheckWidth-1:0] syndrome;
  logic single, double;

  chl_ecc_enc #(
    .DataWidth(DataWidth)
  ) i_enc (
    .data_i(data),
    .code_o(code)
  );

  chl_ecc_dec #(
    .DataWidth(DataWidth)
  ) i_dec (
    .code_i    (code ^ flip),
    .data_o    (data_out),
    .syndrome_o(syndrome),
    .single_o  (single),
    .double_o  (double)
  );

  function automatic data_t random_data();
    logic [DataWidth+31:0] value;
    for (int unsigned w = 0; w < DataWidth; w += 32) value[w +: 32] = $urandom();
    return value[DataWidth-1:0];
  endfunction

  function automatic data_t stimulus(int unsigned n);
    if (n == 0) return '0;
    if (n == 1) return '1;
    return random_data();
  endfunction

  // Errors flipped so far: none, one or two.
  int unsigned flips;

  task automatic check();
    #1;
    if (code[DataWidth-1:0] != data) begin
      $fatal(1, "DataWidth %0d: code word %h does not hold data %h", DataWidth, code, data);
    end
    if ((flips < 2) && (data_out != data)) begin
      $fatal(1, "DataWidth %0d: data %h, flip %h: data_o %h", DataWidth, data, flip, data_out);
    end
    if ((single != (flips == 1)) ||
        (double != (flips == 2)) ||
        ((flips == 0) != (syndrome == '0))) begin
      $fatal(1, "DataWidth %0d: data %h, flip %h: syndrome %h single %0b double %0b", DataWidth,
             data, flip, syndrome, single, double);
    end
  endtask

  task automatic flip_pair(int unsigned a, int unsigned b);
    flip  = (code_t'(1) << a) | (code_t'(1) << b);
    flips = 2;
    check();
  endtask

  initial begin
    done = 1'b0;
    for (int unsigned n = 0; n < NumData; n++) begin
      data  = stimulus(n);
      flip  = '0;
      flips = 0;
      check();
      for (int unsigned a = 0; a < CodeWidth; a++) begin
        flip  = code_t'(1) << a;
        flips = 1;
        check();
      end
      if (n < NumPairData) begin
        for (int unsigned a = 0; a < CodeWidth; a++) begin
          for (int unsigned b = a + 1; b < CodeWidth; b++) flip_pair(a, b);
        end
      end else begin
        for (int unsigned p = 0; p < NumPairs; p++) begin
          int unsigned a, b;
          a = $urandom_range(CodeWidth - 1);
          b = (a + 1 + $urandom_range(CodeWidth - 2)) % CodeWidth;
          flip_pair(a, b);
        end
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
