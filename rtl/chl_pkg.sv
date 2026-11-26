// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Shared types and functions for the chlotzli cells.

package chl_pkg;

  /// Width of an index into `n` items; at least 1, so a single item still gets a signal.
  function automatic int unsigned idx_width(int unsigned n);
    return (n > 1) ? $clog2(n) : 1;
  endfunction

  /// Width of a count from 0 to `n` inclusive; at least 1.
  function automatic int unsigned count_width(int unsigned n);
    return idx_width(n + 1);
  endfunction

  /// Taps of a maximal-length `chl_lfsr` of `width` bits, from 2 to 64, as its `Taps` mask: bit
  /// `k - 1` is set for each term `x^k` of a primitive polynomial `x^width + ... + 1`, so bit
  /// `width - 1` always is. Zero for any other width. The polynomials have few taps (two or four,
  /// six for width 37), so the LFSR needs few XORs; each was checked to be primitive.
  function automatic logic [63:0] lfsr_taps(int unsigned width);
    case (width)
      2: return 64'h3;
      3: return 64'h6;
      4: return 64'hc;
      5: return 64'h14;
      6: return 64'h30;
      7: return 64'h60;
      8: return 64'hb8;
      9: return 64'h110;
      10: return 64'h240;
      11: return 64'h500;
      12: return 64'h829;
      13: return 64'h100d;
      14: return 64'h2015;
      15: return 64'h6000;
      16: return 64'hd008;
      17: return 64'h12000;
      18: return 64'h20400;
      19: return 64'h40023;
      20: return 64'h90000;
      21: return 64'h140000;
      22: return 64'h300000;
      23: return 64'h420000;
      24: return 64'he10000;
      25: return 64'h1200000;
      26: return 64'h2000023;
      27: return 64'h4000013;
      28: return 64'h9000000;
      29: return 64'h14000000;
      30: return 64'h20000029;
      31: return 64'h48000000;
      32: return 64'h80200003;
      33: return 64'h100080000;
      34: return 64'h204000003;
      35: return 64'h500000000;
      36: return 64'h801000000;
      37: return 64'h100000001f;
      38: return 64'h2000000031;
      39: return 64'h4400000000;
      40: return 64'ha000140000;
      41: return 64'h12000000000;
      42: return 64'h300000c0000;
      43: return 64'h63000000000;
      44: return 64'hc0000030000;
      45: return 64'h1b0000000000;
      46: return 64'h300003000000;
      47: return 64'h420000000000;
      48: return 64'hc00000180000;
      49: return 64'h1008000000000;
      50: return 64'h3000000c00000;
      51: return 64'h6000c00000000;
      52: return 64'h9000000000000;
      53: return 64'h18003000000000;
      54: return 64'h30000000030000;
      55: return 64'h40000040000000;
      56: return 64'hc0000600000000;
      57: return 64'h102000000000000;
      58: return 64'h200004000000000;
      59: return 64'h600003000000000;
      60: return 64'hc00000000000000;
      61: return 64'h1800300000000000;
      62: return 64'h3000000000000030;
      63: return 64'h6000000000000000;
      64: return 64'hd800000000000000;
      default: return '0;
    endcase
  endfunction

  /// Round trip of a credit between `chl_credit_tx` and `chl_credit_rx`, in cycles, with
  /// `fwd_stages` register stages on the link and `ret_stages` on the credit return: a credit used
  /// in one cycle can be used again this many cycles later. With at least this many credits, the
  /// link carries an item in every cycle; with fewer, one item per credit in every round trip.
  function automatic int unsigned credit_round_trip(
    int unsigned fwd_stages,
    int unsigned ret_stages
  );
    // One cycle through the receiver's FIFO, and one into the sender's credit count.
    return fwd_stages + ret_stages + 2;
  endfunction

  /// Check bits of the SECDED code of `chl_ecc_enc` and `chl_ecc_dec` for `data_width` data bits:
  /// the fewest `r` with at least `data_width` odd-weight columns of weight 3 or more, of which
  /// there are `2^(r-1) - r`. Zero above `2^15 - 16` data bits.
  function automatic int unsigned ecc_check_width(int unsigned data_width);
    for (int unsigned r = 3; r <= 16; r++) begin
      if ((1 << (r - 1)) - r >= data_width) return r;
    end
    return 0;
  endfunction

  /// Width of a code word of `chl_ecc_enc` and `chl_ecc_dec`: the data and its check bits.
  function automatic int unsigned ecc_code_width(int unsigned data_width);
    return data_width + ecc_check_width(data_width);
  endfunction

  /// Column of data bit `index` in the check matrix of the code with `check_width` check bits:
  /// bit `r` is set if check bit `r` covers it. Columns are the odd-weight values of weight 3 and
  /// more, lightest first and in numeric order within a weight; the check bits' own columns are
  /// the weight-1 values. Cut it to `check_width` bits.
  function automatic logic [15:0] ecc_column(int unsigned check_width, int unsigned index);
    int unsigned n = 0;
    for (int unsigned w = 3; w <= check_width; w += 2) begin
      for (int unsigned v = 0; v < (1 << check_width); v++) begin
        if ($countones(v) == w) begin
          if (n == index) return 16'(v);
          n++;
        end
      end
    end
    return '0;
  endfunction

  /// Implementation of `chl_cut`.
  typedef enum logic [1:0] {
    /// Plain wires: no register, no latency.
    CutBypass,
    /// Two-entry ring buffer. Every item is written once and never moved; `data_o` comes from a
    /// 2:1 mux on the read pointer.
    CutElastic,
    /// Output register plus a skid register. `data_o` comes straight from a flop; an item that
    /// arrives as the output stalls waits in the skid register and is copied over afterwards.
    CutSkid
  } cut_impl_e;

  /// Search direction of `chl_find_first`.
  typedef enum logic {
    /// The lowest matching bit wins.
    FindFromLsb,
    /// The highest matching bit wins.
    FindFromMsb
  } find_dir_e;

  /// Bit value that `chl_find_first` searches for.
  typedef enum logic {
    /// Find a set bit.
    FindOne,
    /// Find a clear bit.
    FindZero
  } find_value_e;

  /// Policy of `chl_arbiter`.
  typedef enum logic {
    /// The lowest-indexed request wins.
    ArbFixed,
    /// The first request above the last accepted winner wins, wrapping around, so every request is
    /// granted within `NumReq` accepted grants.
    ArbRoundRobin
  } arb_policy_e;

  /// Implementation of `chl_stream_arbiter`. Both make the same choices and hold the same state.
  typedef enum logic {
    /// A `chl_arbiter` picks the input, then a `NumIn`:1 mux on its index selects the data, so the
    /// data path starts only once the whole choice is made.
    StreamArbMux,
    /// The data passes through the choice tree itself: every node's choice selects its data at
    /// once, so `data_o` settles about when `idx_o` does.
    StreamArbTree
  } stream_arb_impl_e;

  /// Error correction of `chl_sram_1rw` and `chl_sram_1r1w`.
  typedef enum logic {
    /// None: the SRAM holds the data as it is.
    SramEccNone,
    /// The SECDED code of `chl_ecc_enc` on every byte: one flipped bit per byte is corrected, two
    /// are flagged.
    SramEccSecded
  } sram_ecc_e;

  /// Width of a word in the `chl_tech_sram_*` under `chl_sram_1rw` or `chl_sram_1r1w`: every byte
  /// of `byte_width` bits, with its check bits under `SramEccSecded`.
  function automatic int unsigned sram_code_width(
    int unsigned data_width,
    int unsigned byte_width,
    sram_ecc_e   ecc
  );
    return (data_width / byte_width) *
           ((ecc == SramEccSecded) ? ecc_code_width(byte_width) : byte_width);
  endfunction

endpackage
