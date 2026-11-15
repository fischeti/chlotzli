// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Pipelines a credit link between `chl_credit_tx` and `chl_credit_rx`, such as along a long wire:
// the link, `valid` and its item, through `FwdStages` registers towards the receiver, and the
// credits through `RetStages` registers back. Zero stages are wires. Neither direction needs a
// handshake, so each stage is a plain register; the stages only lengthen the round trip, which
// `chl_pkg::credit_round_trip(FwdStages, RetStages)` gives, and so the credits needed for full
// throughput. Chain several where the link passes several blocks; their stages add up.
//
// The `valid` and credit registers reset to low. The item registers have no reset and load only
// with `valid`, so they do not toggle without an item; `data_o` is meaningless while `valid_o` is
// low.

`include "chlotzli/registers.svh"

module chl_credit_delay #(
  parameter type         data_t,
  parameter int unsigned FwdStages,
  parameter int unsigned RetStages
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  /// Link from the sender.
  input  logic  valid_i,
  input  data_t data_i,
  /// Credits to the sender.
  output logic  credit_o,
  /// Link to the receiver: `valid_i` and `data_i` of `FwdStages` cycles ago.
  output logic  valid_o,
  output data_t data_o,
  /// Credits from the receiver, which reach `credit_o` `RetStages` cycles later.
  input  logic  credit_i
);
  // Link: `valid` and its item.
  if (FwdStages == 0) begin : gen_fwd_wires
    assign valid_o = valid_i;
    assign data_o  = data_i;
  end else begin : gen_fwd_stages
    for (genvar s = 0; s < FwdStages; s++) begin : gen_stage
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

    assign valid_o = gen_stage[FwdStages-1].valid_q;
    assign data_o  = gen_stage[FwdStages-1].data_q;
  end

  // Credit return.
  if (RetStages == 0) begin : gen_ret_wires
    assign credit_o = credit_i;
  end else begin : gen_ret_stages
    logic [RetStages-1:0] credit_q, credit_d;

    if (RetStages == 1) begin : gen_one
      assign credit_d = credit_i;
    end else begin : gen_shift
      assign credit_d = {credit_q[RetStages-2:0], credit_i};
    end
    assign credit_o = credit_q[RetStages-1];

    `CHL_FF(credit_q, credit_d, '0)
  end
endmodule
