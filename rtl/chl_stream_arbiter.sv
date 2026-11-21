// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Merges `NumIn` valid/ready streams into one. The input is picked as `chl_arbiter` with `Policy`
// would pick it; its item goes out unchanged, with `idx_o` naming the input it came from. Items of
// one input keep their order.
//
// An input that keeps its item offered until it is taken also keeps the grant, so `data_o` stays
// stable while the output stalls, even if other inputs start to offer.
//
// `valid_o` and `data_o` depend combinationally on the inputs; each `ready_o` depends on every
// `valid_i` and on `ready_i`. Nothing reaches `valid_o` from `ready_i`. Put a `chl_cut` on either
// side to break these paths.
//
// `Impl` picks how; see `chl_pkg::stream_arb_impl_e`. Both make the same choice every cycle.
//
// `StreamArbTree` gives every input a rank: 2 if it holds a stalled grant, 1 if round robin puts
// it above the last winner, 0 otherwise. In a binary tree, every node passes on the child with the
// higher rank, the low child on a tie, together with its index and data. A node's choice needs
// only three flags from each child (any input, any of rank 1, any of rank 2), so it is ready as
// soon as the children are, and the data follows level by level instead of waiting for the root.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module chl_stream_arbiter #(
  parameter type         data_t,
  parameter int unsigned NumIn,
  parameter chl_pkg::arb_policy_e      Policy = chl_pkg::ArbRoundRobin,
  parameter chl_pkg::stream_arb_impl_e Impl   = chl_pkg::StreamArbTree
) (
  input  logic             clk_i,
  input  logic             rst_ni,
  /// Input handshakes.
  input  logic [NumIn-1:0] valid_i,
  output logic [NumIn-1:0] ready_o,
  input  data_t [NumIn-1:0] data_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o,
  /// Input the output item comes from; meaningless while `valid_o` is low.
  output logic [chl_pkg::idx_width(NumIn)-1:0] idx_o
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumIn);

  typedef logic [IdxWidth-1:0] idx_t;
  // The last winner out of reset: the highest index, so input 0 comes first.
  localparam idx_t LastIdx = idx_t'(NumIn - 1);

  `CHL_STATIC_ASSERT(num_in, NumIn >= 1, "NumIn must be at least 1")

  case (Impl)
    chl_pkg::StreamArbMux: begin : gen_mux
      logic [NumIn-1:0] gnt;

      chl_arbiter #(
        .NumReq(NumIn),
        .Policy(Policy)
      ) i_arbiter (
        .clk_i  (clk_i),
        .rst_ni (rst_ni),
        .req_i  (valid_i),
        .valid_o(valid_o),
        .ready_i(ready_i),
        .gnt_o  (gnt),
        .idx_o  (idx_o)
      );

      assign ready_o = gnt & {NumIn{ready_i}};
      assign data_o  = data_i[idx_o];
    end

    chl_pkg::StreamArbTree: begin : gen_tree
      // The tree is padded to a power of two; padding leaves never offer, so they never win.
      localparam int unsigned NumLeaves = 2 ** IdxWidth;

      // State as in `chl_arbiter`: an offered grant that was not used, and for round robin the
      // last used grant, which starts at the top so the first search starts at 0.
      logic hold_q, hold_d;
      idx_t hold_idx_q, hold_idx_d;
      logic [NumLeaves-1:0] above_last;

      if (Policy == chl_pkg::ArbRoundRobin) begin : gen_round_robin
        idx_t last_q, last_d;

        for (genvar n = 0; n < NumLeaves; n++) begin : gen_above
          assign above_last[n] = (idx_t'(n) > last_q);
        end
        assign last_d = (valid_o && ready_i) ? idx_o : last_q;

        `CHL_FF(last_q, last_d, LastIdx)
      end else begin : gen_fixed
        assign above_last = '0;
      end

      // Level `k` has `NumLeaves >> k` nodes; level `IdxWidth` is the root.
      for (genvar k = 0; k <= IdxWidth; k++) begin : gen_level
        localparam int unsigned NumNodes = NumLeaves >> k;

        // Per node: some input offers, some of rank 1 does, the one of rank 2 does.
        logic [NumNodes-1:0] any, above, held;
        idx_t  idx[NumNodes];
        data_t data[NumNodes];

        if (k == 0) begin : gen_leaves
          for (genvar n = 0; n < NumLeaves; n++) begin : gen_leaf
            assign idx[n] = idx_t'(n);
            if (n < NumIn) begin : gen_input
              assign any[n]   = valid_i[n];
              assign above[n] = valid_i[n] && above_last[n];
              assign held[n]  = valid_i[n] && hold_q && (hold_idx_q == idx_t'(n));
              assign data[n]  = data_i[n];
            end else begin : gen_padding
              assign any[n]   = 1'b0;
              assign above[n] = 1'b0;
              assign held[n]  = 1'b0;
              // Never chosen.
              assign data[n]  = '0;
            end
          end
        end else begin : gen_nodes
          for (genvar n = 0; n < NumNodes; n++) begin : gen_node
            logic lo_any, hi_any, lo_above, hi_above, lo_held, hi_held, take_hi;

            assign lo_any   = gen_level[k-1].any[2*n];
            assign hi_any   = gen_level[k-1].any[2*n+1];
            assign lo_above = gen_level[k-1].above[2*n];
            assign hi_above = gen_level[k-1].above[2*n+1];
            assign lo_held  = gen_level[k-1].held[2*n];
            assign hi_held  = gen_level[k-1].held[2*n+1];

            // The high child wins only with a strictly higher rank, or when the low one is empty.
            assign take_hi = hi_any &&
                             (!lo_any ||
                              (hi_held && !lo_held) ||
                              (hi_above && !lo_above && !lo_held));

            assign any[n]   = lo_any || hi_any;
            assign above[n] = lo_above || hi_above;
            assign held[n]  = lo_held || hi_held;
            assign idx[n]   = take_hi ? gen_level[k-1].idx[2*n+1] : gen_level[k-1].idx[2*n];
            assign data[n]  = take_hi ? gen_level[k-1].data[2*n+1] : gen_level[k-1].data[2*n];
          end
        end
      end

      assign valid_o = gen_level[IdxWidth].any[0];
      assign idx_o   = gen_level[IdxWidth].idx[0];
      assign data_o  = gen_level[IdxWidth].data[0];

      for (genvar i = 0; i < NumIn; i++) begin : gen_ready
        assign ready_o[i] = valid_o && ready_i && (idx_o == idx_t'(i));
      end

      assign hold_d     = valid_o && !ready_i;
      assign hold_idx_d = idx_o;

      `CHL_FF(hold_q, hold_d, 1'b0)
      `CHL_FF(hold_idx_q, hold_idx_d, '0)
    end

    default: begin : gen_invalid_impl
      $fatal(1, "chl_stream_arbiter: unknown Impl %0d", Impl);
    end
  endcase
endmodule
