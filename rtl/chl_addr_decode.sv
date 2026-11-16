// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Address decoder: finds the rule whose range holds `addr_i`. Rule `i` covers `FirstAddr[i]` to
// `LastAddr[i]`, both included, so a rule can end at the top address. Rules may come in any order
// and leave gaps, but may not overlap, which elaboration checks: so at most one rule matches.
// `match_o` is one-hot, or zero on a miss; `idx_o` is the position of the matching rule, and 0 on
// a miss, so it means something only while `hit_o` is high. Send a miss to a default target with
// `hit_o ? idx_o : Default`; give one target several ranges with a rule for each, and map the
// rule's position to the target.
//
// Two comparisons against constants per rule, which synthesis folds to a few gates each where the
// bounds are aligned (and drops entirely for a bound of 0 or all ones), then a `chl_onehot_to_bin`:
// since the rules cannot overlap, the position needs no priority. Combinational.

`include "chlotzli/assertions.svh"

module chl_addr_decode #(
  parameter int unsigned AddrWidth,
  parameter int unsigned NumRules,
  /// First address of each rule.
  parameter logic [NumRules-1:0][AddrWidth-1:0] FirstAddr,
  /// Last address of each rule, included; at least its `FirstAddr`.
  parameter logic [NumRules-1:0][AddrWidth-1:0] LastAddr
) (
  input  logic [AddrWidth-1:0] addr_i,
  /// Some rule holds `addr_i`.
  output logic hit_o,
  /// The rule that holds `addr_i`, one-hot; zero on a miss.
  output logic [NumRules-1:0] match_o,
  /// Position of the rule that holds `addr_i`; 0 on a miss.
  output logic [chl_pkg::idx_width(NumRules)-1:0] idx_o
);
  `CHL_STATIC_ASSERT(addr_width, AddrWidth >= 1, "AddrWidth must be at least 1")
  `CHL_STATIC_ASSERT(num_rules, NumRules >= 1, "NumRules must be at least 1")

  for (genvar i = 0; i < NumRules; i++) begin : gen_rule
    `CHL_STATIC_ASSERT(order, FirstAddr[i] <= LastAddr[i],
                       "A rule's LastAddr must be at least its FirstAddr")
    // Two ranges are apart when one ends before the other starts. The failing pair is in the
    // scope the tool reports, `gen_rule[i].gen_other[j]`.
    for (genvar j = i + 1; j < NumRules; j++) begin : gen_other
      `CHL_STATIC_ASSERT(overlap, LastAddr[i] < FirstAddr[j] || LastAddr[j] < FirstAddr[i],
                         "Two rules overlap")
    end

    assign match_o[i] = (addr_i >= FirstAddr[i]) && (addr_i <= LastAddr[i]);
  end

  assign hit_o = |match_o;

  chl_onehot_to_bin #(
    .Width(NumRules)
  ) i_onehot_to_bin (
    .in_i (match_o),
    .idx_o(idx_o)
  );
endmodule
