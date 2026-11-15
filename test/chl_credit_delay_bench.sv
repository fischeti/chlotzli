// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_credit_delay` with random `valid_i`, `data_i` and `credit_i` in every cycle. In every
// cycle, `valid_o` must be `valid_i` of `FwdStages` cycles ago, `data_o` its item whenever
// `valid_o` is high, and `credit_o` `credit_i` of `RetStages` cycles ago; each low until its
// stages have filled after reset. Raises `done_o` after `NumCycles` cycles.

module chl_credit_delay_bench #(
  parameter int unsigned FwdStages,
  parameter int unsigned RetStages,
  parameter int unsigned NumCycles = 3000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] item_t;

  logic  in_valid, out_valid, in_credit, out_credit;
  item_t in_data, out_data;

  chl_credit_delay #(
    .data_t   (item_t),
    .FwdStages(FwdStages),
    .RetStages(RetStages)
  ) i_dut (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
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
    done_o    = 1'b0;
    @(posedge rst_ni);
    for (int unsigned c = 0; c < NumCycles; c++) begin
      @(negedge clk_i);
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
    done_o = 1'b1;
  end
endmodule
