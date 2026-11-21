// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Weighted round-robin arbiter: like `chl_arbiter` with `ArbRoundRobin`, but the winner keeps its
// turn for up to `weight_i` used grants in a row while it keeps requesting; then the turn moves to
// the next request above it, wrapping around. With every request always asking, each gets a share
// of the grants in proportion to its weight. A weight of 0 counts as 1, so no request is starved
// by accident; with all weights 1 this is plain round robin. A waiting request is granted within
// the sum of the other requests' weights in used grants.
//
// The grant is offered like a valid/ready handshake and held through a stall, as in `chl_arbiter`.
// `weight_i` is read only when a grant is used, to decide whether the turn goes on; a change takes
// effect from the next used grant. `req_i` reaches the outputs combinationally; `weight_i` and
// `ready_i` only reach the state.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_arbiter_weighted #(
  parameter int unsigned NumReq,
  parameter int unsigned WeightWidth
) (
  input  logic clk_i,
  input  logic rst_ni,
  input  logic [NumReq-1:0] req_i,
  /// Grants per turn of each request; 0 counts as 1.
  input  logic [NumReq-1:0][WeightWidth-1:0] weight_i,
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
  typedef logic [WeightWidth-1:0] weight_t;

  `CHL_STATIC_ASSERT(num_req, NumReq >= 1, "NumReq must be at least 1")
  `CHL_STATIC_ASSERT(weight_width, WeightWidth >= 1, "WeightWidth must be at least 1")

  // Turn state: the last winner, the grants it used in its turn, and whether it has more left.
  // At reset no turn is open and the search starts at 0.
  idx_t    last_q, last_d;
  weight_t used_q, used_d;
  logic    more_q, more_d;

  logic accept;
  assign accept = valid_o && ready_i;

  // Candidates come from the last winner on while its turn lasts, else from above it.
  logic [NumReq-1:0] above_last, req_above;
  logic any_req, above_found;
  idx_t first_idx, above_idx, pick_idx;

  for (genvar i = 0; i < NumReq; i++) begin : gen_above
    assign above_last[i] = more_q ? (idx_t'(i) >= last_q) : (idx_t'(i) > last_q);
  end
  assign req_above = req_i & above_last;

  chl_find_first #(
    .Width(NumReq),
    .Dir  (chl_pkg::FindFromLsb)
  ) i_first (
    .in_i   (req_i),
    .found_o(any_req),
    .idx_o  (first_idx)
  );

  chl_find_first #(
    .Width(NumReq),
    .Dir  (chl_pkg::FindFromLsb)
  ) i_above (
    .in_i   (req_above),
    .found_o(above_found),
    .idx_o  (above_idx)
  );

  // A candidate from the last winner on comes first; else wrap around to the lowest request.
  assign pick_idx = above_found ? above_idx : first_idx;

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

  // A used grant either goes on the winner's turn or opens a new one.
  logic same_turn;

  always_comb begin
    same_turn = more_q && (idx_o == last_q);
    last_d    = last_q;
    used_d    = used_q;
    more_d    = more_q;
    if (accept) begin
      last_d = idx_o;
      // `more_q` means `used_q` is below a weight, so the increment cannot overflow.
      used_d = same_turn ? used_q + weight_t'(1) : weight_t'(1);
      // At least one grant is used, so a weight of 0 ends the turn just like a weight of 1.
      more_d = (used_d < weight_i[idx_o]);
    end
  end

  `CHL_FF(last_q, last_d, LastIdx)
  `CHL_FF(used_q, used_d, '0)
  `CHL_FF(more_q, more_d, 1'b0)
  `CHL_FF(hold_q, hold_d, 1'b0)
  `CHL_FF(hold_idx_q, hold_idx_d, '0)
endmodule
