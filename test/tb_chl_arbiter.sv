// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_arbiter` against a loop-based model. Every cycle, `valid_o`, `idx_o` and `gnt_o` must
// match the model exactly. First the requesters follow valid/ready rules: each holds its request
// until it is granted and the grant is used. There, round robin must also serve every waiting
// request within `NumReq - 1` grants to others. Then the requests toggle at random, to drop held
// grants. Passes after both phases. The sizes
// cover a single request, non-powers of two, and powers of two.

(* astli_test *)
module tb_chl_arbiter;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// A single request.
    Single,
    /// The smallest power of two above one.
    RrPow2Min,
    /// The smallest number of requests that is no power of two.
    RrNonPow2Min,
    /// Another that is no power of two.
    RrNonPow2,
    /// A larger power of two.
    RrPow2,
    /// Fixed priority, a power of two.
    FixedPow2,
    /// Fixed priority, no power of two.
    FixedNonPow2
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Single;
  /// Cycles of requesters that hold their requests until served.
  parameter int unsigned NumHeld   = 3000;
  /// Cycles of requests that toggle at random.
  parameter int unsigned NumRandom = 1000;

  typedef struct packed {
    int unsigned          num_req;
    chl_pkg::arb_policy_e policy;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, chl_pkg::ArbRoundRobin}, // Single
      '{2, chl_pkg::ArbRoundRobin}, // RrPow2Min
      '{3, chl_pkg::ArbRoundRobin}, // RrNonPow2Min
      '{5, chl_pkg::ArbRoundRobin}, // RrNonPow2
      '{8, chl_pkg::ArbRoundRobin}, // RrPow2
      '{4, chl_pkg::ArbFixed},      // FixedPow2
      '{7, chl_pkg::ArbFixed}       // FixedNonPow2
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned          NumReq = Cfg.num_req;
  localparam chl_pkg::arb_policy_e Policy = Cfg.policy;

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

  logic [NumReq-1:0] req, gnt;
  logic valid, ready;
  idx_t idx;

  chl_arbiter #(
    .NumReq(NumReq),
    .Policy(Policy)
  ) i_dut (
    .clk_i  (clk),
    .rst_ni (rst_n),
    .req_i  (req),
    .valid_o(valid),
    .ready_i(ready),
    .gnt_o  (gnt),
    .idx_o  (idx)
  );

  // Cycles since reset; the held phase comes first.
  int unsigned cycle;
  logic        held_phase;
  // Requests whose grant was used at the last clock edge.
  logic [NumReq-1:0] served;

  assign held_phase = (cycle < NumHeld);

  // Requesters and sink, driven at the falling edge.
  initial begin
    cycle = 0;
    req   = '0;
    ready = 1'b0;
    @(posedge rst_n);
    forever begin
      @(negedge clk);
      cycle++;
      for (int unsigned i = 0; i < NumReq; i++) begin
        if (!held_phase || !req[i] || served[i]) req[i] = ($urandom_range(1) == 0);
      end
      ready = ($urandom_range(3) != 0);
    end
  end

  // Model state: the last used grant, and an offered grant that was not used.
  int unsigned last, hold_idx;
  logic        hold;
  // Grants to others while each request waits.
  int unsigned waited[NumReq];

  int unsigned expected;
  logic        expected_valid;

  initial begin
    last     = NumReq - 1;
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
      end else if (Policy == chl_pkg::ArbFixed) begin
        for (int i = NumReq - 1; i >= 0; i--) if (req[i]) expected = i;
      end else begin
        // The first request after `last`, wrapping around.
        for (int k = NumReq; k >= 1; k--) begin
          if (req[(last+k)%NumReq]) expected = (last + k) % NumReq;
        end
      end

      if (valid != expected_valid) begin
        $fatal(1, "%0d/%0d: valid_o %0b for req %b", NumReq, Policy, valid, req);
      end
      if (expected_valid && (idx != idx_t'(expected))) begin
        $fatal(1, "%0d/%0d: idx_o %0d, expected %0d, req %b", NumReq, Policy, idx, expected, req);
      end
      if (gnt != (expected_valid ? (NumReq'(1) << expected) : '0)) begin
        $fatal(1, "%0d/%0d: gnt_o %b, expected %0d, req %b", NumReq, Policy, gnt, expected, req);
      end

      served = '0;
      if (valid && ready) begin
        served[expected] = 1'b1;
        last             = expected;
        // Fairness: count the grant against everyone else still waiting.
        for (int unsigned i = 0; i < NumReq; i++) begin
          if (i == expected) begin
            waited[i] = 0;
          end else if (req[i] && held_phase) begin
            waited[i]++;
            if ((Policy == chl_pkg::ArbRoundRobin) && (waited[i] > NumReq - 1)) begin
              $fatal(1, "%0d/%0d: request %0d waited %0d grants", NumReq, Policy, i, waited[i]);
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
