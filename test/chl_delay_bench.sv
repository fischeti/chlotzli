// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_delay` with random `valid_i` and `data_i` in every cycle. In every cycle, `valid_o`
// must be `valid_i` of `Stages` cycles ago, low for the first `Stages` cycles after reset, and
// `data_o` its item whenever `valid_o` is high. Raises `done_o` after `NumCycles` cycles.

module chl_delay_bench #(
  parameter int unsigned Stages,
  parameter int unsigned NumCycles = 3000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  typedef logic [15:0] item_t;

  logic  in_valid, out_valid;
  item_t in_data, out_data;

  chl_delay #(
    .data_t(item_t),
    .Stages(Stages)
  ) i_dut (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(in_valid),
    .data_i (in_data),
    .valid_o(out_valid),
    .data_o (out_data)
  );

  // Inputs as driven in each cycle so far.
  logic  past_valid[NumCycles];
  item_t past_data[NumCycles];

  initial begin
    in_valid = 1'b0;
    in_data  = '0;
    done_o   = 1'b0;
    @(posedge rst_ni);
    for (int unsigned c = 0; c < NumCycles; c++) begin
      @(negedge clk_i);
      in_valid      = ($urandom_range(1) != 0);
      in_data       = item_t'($urandom);
      past_valid[c] = in_valid;
      past_data[c]  = in_data;
      #1;
      if (c < Stages) begin
        if (out_valid) $fatal(1, "Stages %0d: valid_o high %0d cycles after reset", Stages, c);
      end else begin
        if (out_valid != past_valid[c-Stages]) begin
          $fatal(1, "Stages %0d: cycle %0d: valid_o %0b, expected %0b", Stages, c, out_valid,
                 past_valid[c-Stages]);
        end
        if (out_valid && (out_data != past_data[c-Stages])) begin
          $fatal(1, "Stages %0d: cycle %0d: data_o %0h, expected %0h", Stages, c, out_data,
                 past_data[c-Stages]);
        end
      end
    end
    done_o = 1'b1;
  end
endmodule
