// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Spill register: cuts every combinational path between its ports, including `ready`, at full
// throughput. It holds up to two items; with `Bypass = 1` it is plain wires.

`include "chlotzli/registers.svh"

module chl_spill_reg #(
  parameter type data_t = logic,
  parameter bit  Bypass = 1'b0
) (
  input  logic  clk_i,
  input  logic  rst_ni,
  /// Input handshake.
  input  logic  valid_i,
  output logic  ready_o,
  input  data_t data_i,
  /// Output handshake.
  output logic  valid_o,
  input  logic  ready_i,
  output data_t data_o
);
  if (Bypass) begin : gen_bypass
    assign valid_o = valid_i;
    assign ready_o = ready_i;
    assign data_o  = data_i;
  end else begin : gen_spill
    // Stage A takes the input; stage B holds an item A could not hand on.
    data_t a_data_q, b_data_q;
    logic  a_full_q, b_full_q;
    logic  a_fill, a_drain, b_fill, b_drain;

    assign a_fill  = valid_i && ready_o;
    assign a_drain = a_full_q && !b_full_q;
    assign b_fill  = a_drain && !ready_i;
    assign b_drain = b_full_q && ready_i;

    `CHL_FFLNR(a_data_q, data_i, a_fill)
    `CHL_FF(a_full_q, a_fill || (a_full_q && !a_drain), 1'b0)
    `CHL_FFLNR(b_data_q, a_data_q, b_fill)
    `CHL_FF(b_full_q, b_fill || (b_full_q && !b_drain), 1'b0)

    assign ready_o = !a_full_q || !b_full_q;
    assign valid_o = a_full_q || b_full_q;
    assign data_o  = b_full_q ? b_data_q : a_data_q;
  end
endmodule
