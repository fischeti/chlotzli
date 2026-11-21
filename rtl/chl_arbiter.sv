// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Grants one of `NumReq` requests, chosen by `Policy`; see `chl_pkg::arb_policy_e`. The grant is
// offered like a valid/ready handshake: `valid_o` is high whenever some request is, and the grant
// counts as used in a cycle where `ready_i` is high too. Only a used grant moves round robin on, so
// a stalled winner keeps its turn.
//
// A grant that is offered but not used holds while its request stays high: a request that arrives
// in between cannot take it over, so anything selected by the grant stays stable through a stall.
// If the held request drops, the arbiter chooses again.
//
// `req_i` reaches the outputs combinationally; `ready_i` only reaches the state. The choice is a
// `chl_find_first` tree over the requests; round robin runs a second tree over the requests above
// the last winner and prefers its result, so the depth stays logarithmic in `NumReq`.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_arbiter #(
  parameter int unsigned          NumReq,
  parameter chl_pkg::arb_policy_e Policy = chl_pkg::ArbRoundRobin
) (
  input  logic clk_i,
  input  logic rst_ni,
  input  logic [NumReq-1:0] req_i,
  /// Some request is granted.
  output logic valid_o,
  /// The grant is used this cycle.
  input  logic ready_i,
  /// One-hot grant; zero while `valid_o` is low.
  output logic [NumReq-1:0] gnt_o,
  /// Position of the granted request; meaningless while `valid_o` is low.
  output logic [chl_pkg::idx_width(NumReq)-1:0] idx_o
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumReq);

  typedef logic [IdxWidth-1:0] idx_t;
  // The last winner out of reset: the highest index, so input 0 comes first.
  localparam idx_t LastIdx = idx_t'(NumReq - 1);

  `CHL_STATIC_ASSERT(num_req, NumReq >= 1, "NumReq must be at least 1")

  logic any_req, accept;
  idx_t first_idx, pick_idx;

  assign accept = valid_o && ready_i;

  // The lowest request; fixed priority takes it, round robin falls back to it.
  chl_find_first #(
    .Width(NumReq),
    .Dir  (chl_pkg::FindFromLsb)
  ) i_first (
    .in_i   (req_i),
    .found_o(any_req),
    .idx_o  (first_idx)
  );

  case (Policy)
    chl_pkg::ArbFixed: begin : gen_fixed
      assign pick_idx = first_idx;
    end

    chl_pkg::ArbRoundRobin: begin : gen_round_robin
      // Position of the last used grant. It starts at the top, so the first search starts at 0.
      idx_t last_q, last_d;
      logic [NumReq-1:0] above_last, req_above;
      logic above_found;
      idx_t above_idx;

      for (genvar i = 0; i < NumReq; i++) begin : gen_above
        assign above_last[i] = (idx_t'(i) > last_q);
      end
      assign req_above = req_i & above_last;

      chl_find_first #(
        .Width(NumReq),
        .Dir  (chl_pkg::FindFromLsb)
      ) i_above (
        .in_i   (req_above),
        .found_o(above_found),
        .idx_o  (above_idx)
      );

      // A request above the last winner comes first; else wrap around to the lowest.
      assign pick_idx = above_found ? above_idx : first_idx;
      assign last_d   = accept ? idx_o : last_q;

      `CHL_FF(last_q, last_d, LastIdx)
    end

    default: begin : gen_invalid_policy
      $fatal(1, "chl_arbiter: unknown Policy %0d", Policy);
    end
  endcase

  // An offered grant that was not used. It holds while its request does.
  logic hold_q, hold_d, hold;
  idx_t hold_idx_q, hold_idx_d;

  assign hold    = hold_q && req_i[hold_idx_q];
  assign valid_o = any_req;
  assign idx_o   = hold ? hold_idx_q : pick_idx;

  for (genvar i = 0; i < NumReq; i++) begin : gen_gnt
    assign gnt_o[i] = valid_o && (idx_o == idx_t'(i));
  end

  assign hold_d     = valid_o && !ready_i;
  assign hold_idx_d = idx_o;

  `CHL_FF(hold_q, hold_d, 1'b0)
  `CHL_FF(hold_idx_q, hold_idx_d, '0)
endmodule
