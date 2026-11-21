// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Proof harness for `chl_rob`, for `just formal`: one reorder buffer against a model, a queue in
// allocation order that shifts toward its head, under every sequence of allocations, writes,
// `ready_i` and resets that keeps to the cell's rules: each allocated slot takes exactly one write,
// at the earliest in the cycle it is allocated, and no two ports write one slot in a cycle.
// Allocation needs no rule; its `valid` may come and go.
//
// Each model entry keeps the slot index it was given, whether its result is written, and the
// result. In every cycle out of reset, `alloc_ready_o`, `alloc_idx_o`, `valid_o` and, while
// `valid_o` is high, `data_o` must be what the model gives: slots go out in ring order, and each
// result leaves in allocation order, from the cycle after it is written, as the one written to
// its slot. The covers show a full buffer, a result written behind a waiting head, an allocation
// and a release in one cycle, a write in the cycle of its allocation, and two ports writing at
// once.

`include "chlotzli/assertions.svh"
`include "chlotzli/registers.svh"

module fv_chl_rob #(
  parameter int unsigned Depth     = 4,
  parameter int unsigned NumWr     = 2,
  parameter int unsigned DataWidth = 4
) (
  input logic             clk_i,
  input logic             rst_ni,
  input logic             alloc_valid_i,
  input logic [NumWr-1:0] wr_valid_i,
  input logic [NumWr-1:0][chl_pkg::idx_width(Depth)-1:0] wr_idx_i,
  input logic [NumWr-1:0][DataWidth-1:0] wr_data_i,
  input logic ready_i
);
  localparam int unsigned IdxWidth   = chl_pkg::idx_width(Depth);
  localparam int unsigned CountWidth = chl_pkg::count_width(Depth);

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [IdxWidth-1:0] idx_t;
  typedef logic [CountWidth-1:0] count_t;

  typedef struct packed {
    /// The result is written.
    logic  done;
    /// The slot the entry was given.
    idx_t  idx;
    data_t data;
  } entry_t;

  logic  alloc_ready, valid;
  idx_t  alloc_idx;
  data_t data;

  chl_rob #(
    .data_t(data_t),
    .Depth (Depth),
    .NumWr (NumWr)
  ) i_rob (
    .clk_i        (clk_i),
    .rst_ni       (rst_ni),
    .alloc_valid_i(alloc_valid_i),
    .alloc_ready_o(alloc_ready),
    .alloc_idx_o  (alloc_idx),
    .wr_valid_i   (wr_valid_i),
    .wr_idx_i     (wr_idx_i),
    .wr_data_i    (wr_data_i),
    .valid_o      (valid),
    .ready_i      (ready_i),
    .data_o       (data)
  );

  // Every trace starts in reset; `start_q` marks its first cycle. A proof takes the initial value
  // as the state the trace starts in, which only this register needs.
  (* astli_allow = "variable-initializer" *) logic start_q = 1'b1;
  always_ff @(posedge clk_i) start_q <= 1'b0;
  `CHL_ASSUME(reset_first, !start_q || !rst_ni, "the trace does not start in reset", clk_i, 1'b1)

  // The model: entry 0 is the oldest. `with_alloc` adds the entry allocated in this cycle, which a
  // port may write at once; `written` then takes this cycle's writes, and `model_d` the release.
  entry_t [Depth-1:0] model_q, model_d, with_alloc, written;
  count_t             model_count_q, model_count_d, count_with_alloc;
  idx_t model_next_q, model_next_d;
  logic alloc, pop;
  // `wr_hit[p][k]`: port `p` writes entry `k`, which waits for its result.
  logic [NumWr-1:0][Depth-1:0] wr_hit;

  assign alloc = alloc_valid_i && alloc_ready;
  assign pop   = valid && ready_i;

  always_comb begin
    with_alloc       = model_q;
    count_with_alloc = model_count_q;
    if (alloc) begin
      with_alloc[model_count_q] = '{done: 1'b0, idx: alloc_idx, data: '0};
      count_with_alloc          = model_count_q + count_t'(1);
    end

    written = with_alloc;
    for (int unsigned p = 0; p < NumWr; p++) begin
      for (int unsigned k = 0; k < Depth; k++) begin
        wr_hit[p][k] = wr_valid_i[p] &&
                       (count_t'(k) < count_with_alloc) &&
                       !with_alloc[k].done &&
                       (with_alloc[k].idx == wr_idx_i[p]);
        if (wr_hit[p][k]) begin
          written[k].done = 1'b1;
          written[k].data = wr_data_i[p];
        end
      end
    end

    model_d       = pop ? written >> $bits(entry_t) : written;
    model_count_d = count_with_alloc - count_t'(pop);
    model_next_d  = model_next_q;
    if (alloc) model_next_d = (model_next_q == idx_t'(Depth - 1)) ? '0 : model_next_q + idx_t'(1);
  end

  `CHL_FF(model_q, model_d, '0)
  `CHL_FF(model_count_q, model_count_d, '0)
  `CHL_FF(model_next_q, model_next_d, '0)

  // The cell's rules on the writes: a write goes to a slot that waits for it, and two ports never
  // write one slot in a cycle. Out-of-range indices and second writes are both writes to no
  // waiting slot.
  for (genvar p = 0; p < NumWr; p++) begin : gen_port
    `CHL_ASSUME(slot_waiting, !wr_valid_i[p] || (wr_hit[p] != '0),
                "write to a slot that is free or already written")
    for (genvar q = p + 1; q < NumWr; q++) begin : gen_other
      `CHL_ASSUME(one_writer, !(wr_valid_i[p] && wr_valid_i[q] && (wr_idx_i[p] == wr_idx_i[q])),
                  "two ports write one slot in a cycle")
    end
  end

  `CHL_ASSERT(alloc_ready, alloc_ready == (model_count_q != count_t'(Depth)),
              "alloc_ready_o differs from the model")
  `CHL_ASSERT(alloc_idx, alloc_idx == model_next_q, "alloc_idx_o is not the next slot in the ring")
  `CHL_ASSERT(valid, valid == ((model_count_q != '0) && model_q[0].done),
              "valid_o differs from the model")
  `CHL_ASSERT(data, !valid || (data == model_q[0].data), "data_o differs from the model's head")

  `CHL_COVER(full, !alloc_ready)
  `CHL_COVER(alloc_and_pop, alloc && pop)
  `CHL_COVER(write_on_alloc, alloc && (wr_hit[0][model_count_q]))
  if (Depth >= 2) begin : gen_cover_order
    `CHL_COVER(out_of_order, (int'(model_count_q) >= 2) && !model_q[0].done && model_q[1].done)
  end
  if (NumWr >= 2) begin : gen_cover_multi
    `CHL_COVER(writes_together, wr_valid_i[0] && wr_valid_i[1])
  end
endmodule
