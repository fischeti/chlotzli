// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Delays a stream without back-pressure, `valid` and its item, by `Stages` cycles: a chain of
// plain registers, such as to pipeline a long wire. `Stages = 0` is wires. There is no `ready`:
// every item goes through, so use it only where nothing pushes back, such as the link and the
// credit return between `chl_credit_tx` and `chl_credit_rx`. A valid/ready stream needs
// `chl_cut` instead.
//
// The `valid` registers reset to low; the item registers have no reset and load only with
// `valid`, so they do not toggle without an item. `data_o` is meaningless while `valid_o` is
// low.

`include "chlotzli/registers.svh"

module chl_delay #(
  parameter type         data_t,
  parameter int unsigned Stages
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  input  logic  valid_i,
  input  data_t data_i,
  /// `valid_i` and `data_i` of `Stages` cycles ago.
  output logic  valid_o,
  output data_t data_o
);
  if (Stages == 0) begin : gen_wires
    assign valid_o = valid_i;
    assign data_o  = data_i;
  end else begin : gen_stages
    for (genvar s = 0; s < Stages; s++) begin : gen_stage
      logic  valid_d, valid_q;
      data_t data_d, data_q;

      if (s == 0) begin : gen_first
        assign valid_d = valid_i;
        assign data_d  = data_i;
      end else begin : gen_next
        assign valid_d = gen_stage[s-1].valid_q;
        assign data_d  = gen_stage[s-1].data_q;
      end

      `CHL_FF(valid_q, valid_d, 1'b0)
      `CHL_FFLNR(data_q, data_d, valid_d)
    end

    assign valid_o = gen_stage[Stages-1].valid_q;
    assign data_o  = gen_stage[Stages-1].data_q;
  end
endmodule
