// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_credit_delay` with random `valid_i`, `data_i` and `credit_i` in every cycle. In every
// cycle, `valid_o` must be `valid_i` of `FwdStages` cycles ago, `data_o` its item whenever
// `valid_o` is high, and `credit_o` `credit_i` of `RetStages` cycles ago; each low until its
// stages have filled after reset. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_credit_delay;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// No stages either way: wires.
    NoStages,
    /// A stage on the link only.
    FwdOnly,
    /// A stage on the return only.
    RetOnly,
    /// A stage each way.
    OneEach,
    /// More stages on the return than on the link.
    RetLonger,
    /// A long link.
    FwdLong
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = NoStages;
  parameter int unsigned NumCycles = 3000;

  typedef struct packed {
    int unsigned fwd_stages;
    int unsigned ret_stages;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{0, 0}, // NoStages
      '{1, 0}, // FwdOnly
      '{0, 1}, // RetOnly
      '{1, 1}, // OneEach
      '{2, 3}, // RetLonger
      '{7, 2}  // FwdLong
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned FwdStages = Cfg.fwd_stages;
  localparam int unsigned RetStages = Cfg.ret_stages;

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
  typedef logic [15:0] item_t;

  logic  in_valid, out_valid, in_credit, out_credit;
  item_t in_data, out_data;

  chl_credit_delay #(
    .data_t   (item_t),
    .FwdStages(FwdStages),
    .RetStages(RetStages)
  ) i_dut (
    .clk_i   (clk),
    .rst_ni  (rst_n),
    .valid_i (in_valid),
    .data_i  (in_data),
    .credit_o(out_credit),
    .valid_o (out_valid),
    .data_o  (out_data),
    .credit_i(in_credit)
  );

  // Inputs as driven in each cycle so far.
  logic  past_valid[NumCycles];
  item_t past_data[NumCycles];
  logic  past_credit[NumCycles];
  logic  expected_valid, expected_credit;

  initial begin
    in_valid  = 1'b0;
    in_data   = '0;
    in_credit = 1'b0;
    done      = 1'b0;
    @(posedge rst_n);
    for (int unsigned c = 0; c < NumCycles; c++) begin
      @(negedge clk);
      in_valid       = ($urandom_range(1) != 0);
      in_data        = item_t'($urandom);
      in_credit      = ($urandom_range(1) != 0);
      past_valid[c]  = in_valid;
      past_data[c]   = in_data;
      past_credit[c] = in_credit;
      #1;
      expected_valid  = (c >= FwdStages) && past_valid[c-FwdStages];
      expected_credit = (c >= RetStages) && past_credit[c-RetStages];
      if (out_valid != expected_valid) begin
        $fatal(1, "%0d/%0d: cycle %0d: valid_o %0b, expected %0b", FwdStages, RetStages, c,
               out_valid, expected_valid);
      end
      if (out_valid && (out_data != past_data[c-FwdStages])) begin
        $fatal(1, "%0d/%0d: cycle %0d: data_o %0h, expected %0h", FwdStages, RetStages, c, out_data,
               past_data[c-FwdStages]);
      end
      if (out_credit != expected_credit) begin
        $fatal(1, "%0d/%0d: cycle %0d: credit_o %0b, expected %0b", FwdStages, RetStages, c,
               out_credit, expected_credit);
      end
    end
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end
endmodule
