// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_find_first` against a reference loop: every input when `Width` is at most 12 bits;
// otherwise zero, all ones, each one-hot and `NumRandom` random inputs, half of them sparse. The
// configurations take each direction and value at least once, and every width but 1 from both
// ends.
//
// The reference and the stimulus are functions, so the timed loop stays small: Verilator turns
// timed processes into coroutines, which compile slowly when large.

(* astli_test *)
module tb_chl_find_first;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A single bit.
    Single,
    /// A small width that is no power of two, for zeros from the MSB.
    OddMsbZero,
    /// A power of two, for zeros from the LSB.
    Pow2LsbZero,
    /// A power of two, for ones from the MSB.
    Pow2MsbOne,
    /// A wide odd width, for ones from the LSB.
    WideLsbOne,
    /// A wide odd width, for zeros from the MSB.
    WideMsbZero
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Single;
  parameter int unsigned NumRandom = 20000;

  typedef struct packed {
    int unsigned          width;
    chl_pkg::find_dir_e   dir;
    chl_pkg::find_value_e value;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, chl_pkg::FindFromLsb, chl_pkg::FindOne},  // Single
      '{3, chl_pkg::FindFromMsb, chl_pkg::FindZero}, // OddMsbZero
      '{8, chl_pkg::FindFromLsb, chl_pkg::FindZero}, // Pow2LsbZero
      '{8, chl_pkg::FindFromMsb, chl_pkg::FindOne},  // Pow2MsbOne
      '{37, chl_pkg::FindFromLsb, chl_pkg::FindOne}, // WideLsbOne
      '{37, chl_pkg::FindFromMsb, chl_pkg::FindZero} // WideMsbZero
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned          Width = Cfg.width;
  localparam chl_pkg::find_dir_e   Dir   = Cfg.dir;
  localparam chl_pkg::find_value_e Value = Cfg.value;

  logic done;

  localparam int unsigned IdxWidth   = chl_pkg::idx_width(Width);
  localparam bit          Exhaustive = (Width <= 12);
  localparam int unsigned NumTests   = Exhaustive ? (1 << Width) : (2 + Width + NumRandom);

  logic [Width-1:0] in;
  logic             found;
  logic [IdxWidth-1:0] idx;

  chl_find_first #(
    .Width(Width),
    .Dir  (Dir),
    .Value(Value)
  ) i_dut (
    .in_i   (in),
    .found_o(found),
    .idx_o  (idx)
  );

  // `{found, idx}` of the first bit equal to `Value` in search order.
  function automatic logic [IdxWidth:0] find_ref(logic [Width-1:0] value);
    for (int unsigned i = 0; i < Width; i++) begin
      int unsigned pos;
      pos = (Dir == chl_pkg::FindFromMsb) ? (Width - 1 - i) : i;
      if (value[pos] == (Value == chl_pkg::FindOne)) return {1'b1, IdxWidth'(pos)};
    end
    return '0;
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
    return random_value(n % 2 == 1);
  endfunction

  initial begin
    logic exp_found;
    logic [IdxWidth-1:0] exp_idx;
    done = 1'b0;
    for (int unsigned n = 0; n < NumTests; n++) begin
      in = stimulus(n);
      {exp_found, exp_idx} = find_ref(in);
      #1;
      if ((found !== exp_found) || (exp_found && (idx !== exp_idx))) begin
        $fatal(
            1,
            "Width %0d dir %0d value %0d: in %b: got found %b idx %0d, expected found %b idx %0d",
            Width, Dir, Value, in, found, idx, exp_found, exp_idx
        );
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
