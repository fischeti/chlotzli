// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_addr_decode` against a loop over its rules: for every address, `hit_o`, `match_o` and
// `idx_o` must match. Narrow address spaces are tried at every address. The wide one is tried at
// 0, the top address, and at every rule's bounds and the addresses just outside them, then at
// `NumRandom` addresses, half of them near a bound. The rules come out of order and with gaps, one
// covers a single address, one ends at the top address, and one covers the whole space.
//
// The reference and the stimulus are functions, so the timed loop stays small: Verilator turns
// timed processes into coroutines, which compile slowly when large.

(* astli_test *)
module tb_chl_addr_decode;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A single rule over the whole address space.
    Whole,
    /// Rules out of order that cover the space without gaps, one of them a single address.
    Contiguous,
    /// Rules out of order with gaps between them, one ending at the top address.
    Gaps,
    /// A 64-bit address space, too large to try every address.
    Wide
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Whole;
  /// Random addresses tried in a space too large to try every one.
  parameter int unsigned NumRandom = 20000;

  localparam int unsigned MaxRules = 8;

  typedef struct packed {
    int unsigned addr_width;
    int unsigned num_rules;
    logic [MaxRules-1:0][63:0] first;
    logic [MaxRules-1:0][63:0] last;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      // Whole
      '{4, 1, '{0: 64'h0, default: '0}, '{0: 64'hf, default: '0}},
      // Contiguous
      '{
          6,
          3,
          '{0: 64'd11, 1: 64'd0, 2: 64'd10, default: '0},
          '{0: 64'd63, 1: 64'd9, 2: 64'd10, default: '0}
      },
      // Gaps
      '{
          8,
          5,
          '{0: 64'h40, 1: 64'h03, 2: 64'hf0, 3: 64'h80, 4: 64'h10, default: '0},
          '{0: 64'h7f, 1: 64'h05, 2: 64'hff, 3: 64'h80, 4: 64'h2a, default: '0}
      },
      // Wide
      '{
          64,
          4,
          '{
              0:       64'h0,
              1:       64'h8000_0000,
              2:       64'h1_0000_0000,
              3:       64'hffff_ffff_ffff_f000,
              default: '0
          },
          '{
              0:       64'hfff,
              1:       64'hbfff_ffff,
              2:       64'h1_0000_0fff,
              3:       64'hffff_ffff_ffff_ffff,
              default: '0
          }
      }
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned AddrWidth = Cfg.addr_width;
  localparam int unsigned NumRules  = Cfg.num_rules;
  localparam int unsigned IdxWidth  = chl_pkg::idx_width(NumRules);

  typedef logic [AddrWidth-1:0] addr_t;
  typedef logic [NumRules-1:0][AddrWidth-1:0] rules_t;

  function automatic rules_t cut(logic [MaxRules-1:0][63:0] bounds);
    rules_t r;
    for (int unsigned i = 0; i < NumRules; i++) r[i] = AddrWidth'(bounds[i]);
    return r;
  endfunction

  localparam rules_t FirstAddr = cut(Cfg.first);
  localparam rules_t LastAddr  = cut(Cfg.last);

  // Every address where there are few enough; else the bounds and random ones.
  localparam bit          Exhaustive = (AddrWidth <= 16);
  localparam int unsigned NumEdges   = 2 + 4 * NumRules;
  localparam int unsigned NumTests   = Exhaustive ? (1 << AddrWidth) : (NumEdges + NumRandom);

  logic done;

  addr_t addr;
  logic  hit;
  logic [NumRules-1:0] match;
  logic [IdxWidth-1:0] idx;

  chl_addr_decode #(
    .AddrWidth(AddrWidth),
    .NumRules (NumRules),
    .FirstAddr(FirstAddr),
    .LastAddr (LastAddr)
  ) i_dut (
    .addr_i (addr),
    .hit_o  (hit),
    .match_o(match),
    .idx_o  (idx)
  );

  // The rules that hold `a`.
  function automatic logic [NumRules-1:0] match_ref(addr_t a);
    logic [NumRules-1:0] m = '0;
    for (int unsigned i = 0; i < NumRules; i++) m[i] = (a >= FirstAddr[i]) && (a <= LastAddr[i]);
    return m;
  endfunction

  // Position of the lowest rule that holds `a`; 0 if none does.
  function automatic logic [IdxWidth-1:0] idx_ref(addr_t a);
    for (int unsigned i = 0; i < NumRules; i++) begin
      if ((a >= FirstAddr[i]) && (a <= LastAddr[i])) return IdxWidth'(i);
    end
    return '0;
  endfunction

  function automatic addr_t random_addr();
    logic [AddrWidth+31:0] a;
    for (int unsigned w = 0; w < AddrWidth; w += 32) a[w +: 32] = $urandom();
    return a[AddrWidth-1:0];
  endfunction

  // Address `k` of the edge addresses: 0, the top address, then each rule's first and last
  // address and the ones just outside, wrapping around.
  function automatic addr_t edge_addr(int unsigned k);
    int unsigned i;
    if (k == 0) return '0;
    if (k == 1) return '1;
    i = (k - 2) / 4;
    case ((k - 2) % 4)
      0: return FirstAddr[i] - addr_t'(1);
      1: return FirstAddr[i];
      2: return LastAddr[i];
      default: return LastAddr[i] + addr_t'(1);
    endcase
  endfunction

  // Test `n`.
  function automatic addr_t stimulus(int unsigned n);
    if (Exhaustive) return addr_t'(n);
    if (n < NumEdges) return edge_addr(n);
    // Half of the random addresses land within 8 of a bound, on either side.
    if (n % 2 == 1) begin
      return edge_addr(2 + $urandom_range(4 * NumRules - 1)) + addr_t'($urandom_range(16)) -
             addr_t'(8);
    end
    return random_addr();
  endfunction

  initial begin
    logic [NumRules-1:0] match_exp;
    logic [IdxWidth-1:0] idx_exp;
    done = 1'b0;
    for (int unsigned n = 0; n < NumTests; n++) begin
      addr      = stimulus(n);
      match_exp = match_ref(addr);
      idx_exp   = idx_ref(addr);
      #1;
      if ((match !== match_exp) || (hit !== (|match_exp)) || (idx !== idx_exp)) begin
        $fatal(1, "%s: addr %h: hit %b match %b idx %0d, expected hit %b match %b idx %0d",
               Config.name(), addr, hit, match, idx, |match_exp, match_exp, idx_exp);
      end
    end
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
