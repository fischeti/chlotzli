// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_arbiter_weighted` against a loop-based model. Every cycle, `valid_o`, `idx_o` and
// `gnt_o` must match the model exactly. Weights are random and include 0. First the requesters
// follow valid/ready rules and the weights stay fixed: each request holds until served, and must
// be served within the sum of the other weights in grants to others. Then the requests toggle at
// random and the weights change now and then. Raises `done_o` after both phases.

module chl_arbiter_weighted_bench #(
  parameter int unsigned NumReq,
  parameter int unsigned WeightWidth,
  /// Cycles of requesters that hold their requests until served, with fixed weights.
  parameter int unsigned NumHeld   = 4000,
  /// Cycles of requests that toggle at random, with weights that change.
  parameter int unsigned NumRandom = 2000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  localparam int unsigned IdxWidth = chl_pkg::idx_width(NumReq);

  typedef logic [IdxWidth-1:0] idx_t;
  typedef logic [WeightWidth-1:0] weight_t;

  logic [NumReq-1:0]    req, gnt;
  weight_t [NumReq-1:0] weight;
  logic valid, ready;
  idx_t idx;

  chl_arbiter_weighted #(
    .NumReq     (NumReq),
    .WeightWidth(WeightWidth)
  ) i_dut (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .req_i   (req),
    .weight_i(weight),
    .valid_o (valid),
    .ready_i (ready),
    .gnt_o   (gnt),
    .idx_o   (idx)
  );

  // Cycles since reset; the held phase comes first.
  int unsigned cycle;
  logic        held_phase;
  // Requests whose grant was used at the last clock edge.
  logic [NumReq-1:0] served;

  assign held_phase = (cycle < NumHeld);

  // A weight as the arbiter counts it.
  function automatic int unsigned effective(weight_t w);
    return (w == '0) ? 1 : w;
  endfunction

  // Requesters, weights and sink, driven at the falling edge. Requests come often, so turns of
  // several grants happen.
  initial begin
    cycle = 0;
    req   = '0;
    ready = 1'b0;
    for (int unsigned i = 0; i < NumReq; i++) weight[i] = weight_t'($urandom());
    @(posedge rst_ni);
    forever begin
      @(negedge clk_i);
      cycle++;
      for (int unsigned i = 0; i < NumReq; i++) begin
        if (!held_phase || !req[i] || served[i]) req[i] = ($urandom_range(3) != 0);
        if (!held_phase && ($urandom_range(63) == 0)) weight[i] = weight_t'($urandom());
      end
      ready = ($urandom_range(3) != 0);
    end
  end

  // Model state: the turn, and an offered grant that was not used.
  int unsigned last, used, hold_idx;
  logic        more, hold;
  // Grants to others while each request waits, and the most it may wait.
  int unsigned waited[NumReq];
  int unsigned bound;

  int unsigned expected;
  logic        expected_valid;

  initial begin
    last     = NumReq - 1;
    used     = 0;
    more     = 1'b0;
    hold     = 1'b0;
    hold_idx = 0;
    served   = '0;
    done_o   = 1'b0;
    for (int unsigned i = 0; i < NumReq; i++) waited[i] = 0;
    @(posedge rst_ni);
    while (cycle < NumHeld + NumRandom) begin
      @(posedge clk_i);

      expected_valid = (req != '0);
      expected       = 0;
      if (hold && req[hold_idx]) begin
        expected = hold_idx;
      end else if (more && req[last]) begin
        expected = last;
      end else begin
        // The first request after `last`, wrapping around.
        for (int k = NumReq; k >= 1; k--) begin
          if (req[(last+k)%NumReq]) expected = (last + k) % NumReq;
        end
      end

      if (valid != expected_valid) begin
        $fatal(1, "%0d/%0d: valid_o %0b for req %b", NumReq, WeightWidth, valid, req);
      end
      if (expected_valid && (idx != idx_t'(expected))) begin
        $fatal(1, "%0d/%0d: idx_o %0d, expected %0d, req %b, last %0d, used %0d, more %0b", NumReq,
               WeightWidth, idx, expected, req, last, used, more);
      end
      if (gnt != (expected_valid ? (NumReq'(1) << expected) : '0)) begin
        $fatal(1, "%0d/%0d: gnt_o %b, expected %0d", NumReq, WeightWidth, gnt, expected);
      end

      served = '0;
      if (valid && ready) begin
        served[expected] = 1'b1;
        used             = (more && (expected == last)) ? used + 1 : 1;
        last             = expected;
        more             = (used < effective(weight[expected]));
        // Fairness: count the grant against everyone else still waiting.
        for (int unsigned i = 0; i < NumReq; i++) begin
          if (i == expected) begin
            waited[i] = 0;
          end else if (req[i] && held_phase) begin
            waited[i]++;
            bound = 0;
            for (int unsigned j = 0; j < NumReq; j++) begin
              if (j != i) bound += effective(weight[j]);
            end
            if (waited[i] > bound) begin
              $fatal(1, "%0d/%0d: request %0d waited %0d grants, bound %0d", NumReq, WeightWidth, i,
                     waited[i], bound);
            end
          end else begin
            waited[i] = 0;
          end
        end
      end
      hold     = valid && !ready;
      hold_idx = expected;
    end
    done_o = 1'b1;
  end
endmodule
