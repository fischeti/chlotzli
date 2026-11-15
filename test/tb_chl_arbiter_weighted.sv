// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_arbiter_weighted` against a loop-based model. Every cycle, `valid_o`, `idx_o` and
// `gnt_o` must match the model exactly. Weights are random and include 0. First the requesters
// follow valid/ready rules and the weights stay fixed: each request holds until served, and must
// be served within the sum of the other weights in grants to others. Then the requests toggle at
// random and the weights change now and then. Passes after both phases. `WeightWidth = 1` allows only
// weights 0 and 1, so that configuration is plain round robin.

(* astli_test *)
module tb_chl_arbiter_weighted;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A single request.
    Single,
    /// The smallest number of requests that is no power of two.
    NonPow2Min,
    /// Weights of 0 and 1 only, so plain round robin.
    PlainRr,
    /// Another that is no power of two.
    NonPow2,
    /// A power of two, with wide weights.
    Pow2
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Single;
  /// Cycles of requesters that hold their requests until served, with fixed weights.
  parameter int unsigned NumHeld   = 4000;
  /// Cycles of requests that toggle at random, with weights that change.
  parameter int unsigned NumRandom = 2000;

  typedef struct packed {
    int unsigned num_req;
    int unsigned weight_width;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, 2}, // Single
      '{3, 3}, // NonPow2Min
      '{4, 1}, // PlainRr
      '{5, 3}, // NonPow2
      '{8, 4}  // Pow2
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned NumReq      = Cfg.num_req;
  localparam int unsigned WeightWidth = Cfg.weight_width;

  logic clk, rst_n, done;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 1'b0;
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
  end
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
    .clk_i   (clk),
    .rst_ni  (rst_n),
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
    @(posedge rst_n);
    forever begin
      @(negedge clk);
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
    done     = 1'b0;
    for (int unsigned i = 0; i < NumReq; i++) waited[i] = 0;
    @(posedge rst_n);
    while (cycle < NumHeld + NumRandom) begin
      @(posedge clk);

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
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
