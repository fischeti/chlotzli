// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_rob` against a model, with random allocations, results written to random waiting slots
// on random ports, and a random `ready_i`, so results come in out of order and the buffer runs
// full and empty. In every cycle, `alloc_ready_o`, `alloc_idx_o` and `valid_o` must match the
// model exactly: a slot is offered when it is free, and the oldest slot's result from the cycle
// after it is written. Results must go out in the order of allocation, each the one written to its
// slot. The configurations cover a single slot, a depth that is no power of two, and several write
// ports. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_rob;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// One slot, one write port.
    Single,
    /// A depth that is no power of two.
    NonPow2,
    /// Several write ports, often writing in the same cycle.
    MultiWr
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Single;
  parameter int unsigned NumCycles = 5000;

  typedef struct packed {
    int unsigned depth;
    int unsigned num_wr;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, 1}, // Single
      '{5, 1}, // NonPow2
      '{8, 3}  // MultiWr
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned Depth    = Cfg.depth;
  localparam int unsigned NumWr    = Cfg.num_wr;
  localparam int unsigned IdxWidth = chl_pkg::idx_width(Depth);

  typedef logic [31:0] data_t;
  typedef logic [IdxWidth-1:0] idx_t;

  logic clk, rst_n;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  logic             alloc_valid, alloc_ready, valid, ready;
  idx_t             alloc_idx;
  logic [NumWr-1:0] wr_valid;
  idx_t [NumWr-1:0] wr_idx;
  data_t [NumWr-1:0] wr_data;
  data_t             data;

  chl_rob #(
    .data_t(data_t),
    .Depth (Depth),
    .NumWr (NumWr)
  ) i_dut (
    .clk_i        (clk),
    .rst_ni       (rst_n),
    .alloc_valid_i(alloc_valid),
    .alloc_ready_o(alloc_ready),
    .alloc_idx_o  (alloc_idx),
    .wr_valid_i   (wr_valid),
    .wr_idx_i     (wr_idx),
    .wr_data_i    (wr_data),
    .valid_o      (valid),
    .ready_i      (ready),
    .data_o       (data)
  );

  // Model: the allocated slots, oldest first; the next slot handed out; and per slot whether it
  // waits for its write or holds its result, and the result.
  idx_t             order[$];
  idx_t             tail;
  logic [Depth-1:0] waiting, done;
  data_t            results[Depth];

  initial begin
    logic             do_alloc, do_pop;
    logic [Depth-1:0] chosen, writable;
    idx_t             slot;
    tail        = '0;
    waiting     = '0;
    done        = '0;
    alloc_valid = 1'b0;
    wr_valid    = '0;
    ready       = 1'b0;
    rst_n       = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    for (int unsigned n = 0; n < NumCycles; n++) begin
      if (alloc_ready != (order.size() < Depth)) begin
        $fatal(1, "alloc_ready_o %0b with %0d slots allocated", alloc_ready, order.size());
      end
      if (alloc_ready && (alloc_idx != tail)) begin
        $fatal(1, "alloc_idx_o %0d, expected %0d", alloc_idx, tail);
      end
      if (valid != ((order.size() != 0) && done[order[0]])) begin
        $fatal(1, "valid_o %0b in cycle %0d", valid, n);
      end
      if (valid && (data != results[order[0]])) begin
        $fatal(1, "data_o %h from slot %0d, expected %h", data, order[0], results[order[0]]);
      end
      alloc_valid = ($urandom_range(3) != 0);
      ready       = ($urandom_range(3) != 0);
      // The outputs depend on the state alone, so the handshakes are known now.
      do_alloc    = alloc_valid && alloc_ready;
      do_pop      = valid && ready;
      // Each port writes a waiting slot no other port picked, half the time; the slot being
      // allocated now counts as waiting.
      writable    = waiting;
      if (do_alloc) writable[tail] = 1'b1;
      chosen = '0;
      for (int unsigned p = 0; p < NumWr; p++) begin
        wr_valid[p] = 1'b0;
        wr_idx[p]   = '0;
        wr_data[p]  = $urandom();
        if (((writable & ~chosen) != '0) && ($urandom_range(1) == 0)) begin
          do slot = idx_t'($urandom_range(Depth - 1));
          while (!writable[slot] || chosen[slot]);
          chosen[slot] = 1'b1;
          wr_valid[p]  = 1'b1;
          wr_idx[p]    = slot;
        end
      end
      @(posedge clk);
      if (do_pop) done[order.pop_front()] = 1'b0;
      if (do_alloc) begin
        order.push_back(tail);
        waiting[tail] = 1'b1;
        tail          = (tail == idx_t'(Depth - 1)) ? '0 : tail + idx_t'(1);
      end
      for (int unsigned p = 0; p < NumWr; p++) begin
        if (wr_valid[p]) begin
          results[wr_idx[p]] = wr_data[p];
          waiting[wr_idx[p]] = 1'b0;
          done[wr_idx[p]]    = 1'b1;
        end
      end
      @(negedge clk);
    end
    $finish;
  end
endmodule
