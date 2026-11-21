// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Proof harness for `chl_stream_arbiter`, for `just formal`: one arbiter of either `Impl` against
// the choice its `Policy` describes, under every sequence of inputs that keeps to the valid/ready
// rule on each stream, and every `ready_i`.
//
// The model chooses with plain loops: a stalled output keeps its input; otherwise fixed priority
// takes the lowest input that offers, and round robin the first above the last accepted winner,
// wrapping around. In every cycle out of reset, `valid_o` must be high exactly when some input
// offers, `idx_o` must be the model's choice, `data_o` that input's item, and `ready_o` must go to
// that input alone, only when the output is taken. So no item is lost or duplicated, and a stalled
// output holds. Round robin must also grant every waiting input within `NumIn - 1` grants to others.
// The covers show a stall that keeps its grant while another input offers, every input offering,
// and for round robin a grant that wraps around and an input that waits the full `NumIn - 1`.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module fv_chl_stream_arbiter #(
  parameter int unsigned          NumIn  = 3,
  parameter chl_pkg::arb_policy_e Policy = chl_pkg::ArbRoundRobin,
  parameter chl_pkg::stream_arb_impl_e Impl = chl_pkg::StreamArbTree,
  parameter int unsigned DataWidth = 4
) (
  input logic             clk_i,
  input logic             rst_ni,
  input logic [NumIn-1:0] valid_i,
  input logic [NumIn-1:0][DataWidth-1:0] data_i,
  input logic ready_i
);
  localparam int unsigned IdxWidth   = chl_pkg::idx_width(NumIn);
  localparam int unsigned CountWidth = chl_pkg::count_width(NumIn);

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [IdxWidth-1:0] idx_t;
  typedef logic [CountWidth-1:0] count_t;

  logic [NumIn-1:0] ready;
  logic             valid;
  data_t            data;
  idx_t             idx;

  chl_stream_arbiter #(
    .data_t(data_t),
    .NumIn (NumIn),
    .Policy(Policy),
    .Impl  (Impl)
  ) i_arbiter (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(valid_i),
    .ready_o(ready),
    .data_i (data_i),
    .valid_o(valid),
    .ready_i(ready_i),
    .data_o (data),
    .idx_o  (idx)
  );

  // Every trace starts in reset; `start_q` marks its first cycle. A proof takes the initial value
  // as the state the trace starts in, which only this register needs.
  (* astli_allow = "variable-initializer" *) logic start_q = 1'b1;
  always_ff @(posedge clk_i) start_q <= 1'b0;
  `CHL_ASSUME(reset_first, !start_q || !rst_ni, "the trace does not start in reset", clk_i, 1'b1)

  for (genvar i = 0; i < NumIn; i++) begin : gen_in
    `CHL_ASSUME_STREAM(in, valid_i[i], ready[i], data_i[i])
  end

  // The model. `stalled_q`: the output was offered and not taken, from input `stalled_idx_q`;
  // `last_q`: the last accepted winner, starting at the top so the first search starts at 0.
  logic             stalled_q, stalled_d, accept, lowest_found, above_found;
  idx_t             stalled_idx_q, last_q, last_d, lowest, above, pick, expected;
  logic [NumIn-1:0] expected_ready;

  assign accept = valid && ready_i;

  always_comb begin
    lowest_found = 1'b0;
    lowest       = '0;
    above_found  = 1'b0;
    above        = '0;
    for (int unsigned i = 0; i < NumIn; i++) begin
      if (valid_i[i] && !lowest_found) begin
        lowest_found = 1'b1;
        lowest       = idx_t'(i);
      end
      if (valid_i[i] && (idx_t'(i) > last_q) && !above_found) begin
        above_found = 1'b1;
        above       = idx_t'(i);
      end
    end
    pick = lowest;
    if ((Policy == chl_pkg::ArbRoundRobin) && above_found) pick = above;
    expected = stalled_q ? stalled_idx_q : pick;
    for (int unsigned i = 0; i < NumIn; i++) begin
      expected_ready[i] = accept && (expected == idx_t'(i));
    end
  end

  assign stalled_d = valid && !ready_i;
  assign last_d    = accept ? expected : last_q;

  `CHL_FF(stalled_q, stalled_d, 1'b0)
  `CHL_FF(stalled_idx_q, expected, '0)
  `CHL_FF(last_q, last_d, idx_t'(NumIn - 1))

  `CHL_ASSERT(valid, valid == (valid_i != '0), "valid_o is not high exactly when an input offers")
  `CHL_ASSERT(idx, !valid || (idx == expected), "idx_o is not the input the policy chooses")
  `CHL_ASSERT(data, !valid || (data == data_i[expected]), "data_o is not the chosen input's item")
  `CHL_ASSERT(ready, ready == expected_ready,
              "ready_o does not go to the chosen input alone, when the output is taken")

  `CHL_COVER(stall_with_rival,
             stalled_q && valid && ((valid_i & ~(NumIn'(1) << stalled_idx_q)) != '0))
  `CHL_COVER(all_offer, valid_i == '1)

  // Round robin: `wait_q[i]` counts the grants to other inputs while input `i` waits.
  if (Policy == chl_pkg::ArbRoundRobin) begin : gen_fair
    count_t [NumIn-1:0] wait_q, wait_d;

    for (genvar i = 0; i < NumIn; i++) begin : gen_wait
      assign wait_d[i] = (!valid_i[i] || ready[i]) ? '0 : wait_q[i] + count_t'(accept);

      `CHL_ASSERT(fair, int'(wait_q[i]) < int'(NumIn),
                  "an input waited NumIn grants to others or more")
    end

    `CHL_FF(wait_q, wait_d, '0)

    if (NumIn >= 2) begin : gen_cover
      `CHL_COVER(wrap, accept && (expected <= last_q))
      `CHL_COVER(longest_wait, wait_q[0] == count_t'(NumIn - 1))
    end
  end
endmodule
