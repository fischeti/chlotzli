// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Valid/ready cut: breaks every combinational path between its ports, `ready` included, at full
// throughput and one cycle of latency. Items pass through unchanged and in order. `Impl` picks how
// the two entries are built; see `chl_pkg::cut_impl_e`.

`include "chlotzli/registers.svh"

module chl_cut #(
  parameter type data_t,
  parameter chl_pkg::cut_impl_e Impl = chl_pkg::CutElastic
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
  case (Impl)
    chl_pkg::CutBypass: begin : gen_bypass
      assign valid_o = valid_i;
      assign ready_o = ready_i;
      assign data_o  = data_i;
    end

    chl_pkg::CutElastic: begin : gen_elastic
      data_t      mem_q[2];
      logic [1:0] mem_load;
      logic       wr_ptr_q, wr_ptr_d, rd_ptr_q, rd_ptr_d;
      // Equal pointers mean empty or full; this tells them apart.
      logic       full_q, full_d;
      logic       push, pop;

      assign push    = valid_i && ready_o;
      assign pop     = valid_o && ready_i;
      assign ready_o = !full_q;
      assign valid_o = full_q || (wr_ptr_q != rd_ptr_q);
      assign data_o  = mem_q[rd_ptr_q];

      assign wr_ptr_d = wr_ptr_q ^ push;
      assign rd_ptr_d = rd_ptr_q ^ pop;
      // Full stays full until a pop; it fills when a push meets one held item and nothing leaves.
      // No push can happen while full.
      assign full_d   = full_q ? !pop : (push && !pop && (wr_ptr_q != rd_ptr_q));

      for (genvar i = 0; i < 2; i++) begin : gen_entry
        assign mem_load[i] = push && (wr_ptr_q == 1'(i));
        `CHL_FFLNR(mem_q[i], data_i, mem_load[i])
      end

      `CHL_FF(wr_ptr_q, wr_ptr_d, 1'b0)
      `CHL_FF(rd_ptr_q, rd_ptr_d, 1'b0)
      `CHL_FF(full_q, full_d, 1'b0)
    end

    chl_pkg::CutSkid: begin : gen_skid
      data_t out_q, out_d, skid_q;
      logic  out_valid_q, out_valid_d, skid_valid_q, skid_valid_d;
      logic  push, out_free, out_load, skid_load;

      assign push      = valid_i && ready_o;
      // The output register can take an item: it is empty or hands its item on this cycle.
      assign out_free  = !out_valid_q || ready_i;
      // Refill the output from the skid register first, else straight from the input.
      assign out_load  = out_free && (skid_valid_q || push);
      // An item that arrives while the output is stalled waits in the skid register.
      assign skid_load = push && !out_free;

      assign out_d        = skid_valid_q ? skid_q : data_i;
      assign out_valid_d  = out_free ? (skid_valid_q || push) : 1'b1;
      assign skid_valid_d = (skid_valid_q || push) && !out_free;

      `CHL_FFLNR(out_q, out_d, out_load)
      `CHL_FFLNR(skid_q, data_i, skid_load)
      `CHL_FF(out_valid_q, out_valid_d, 1'b0)
      `CHL_FF(skid_valid_q, skid_valid_d, 1'b0)

      assign ready_o = !skid_valid_q;
      assign valid_o = out_valid_q;
      assign data_o  = out_q;
    end

    default: begin : gen_invalid
      $fatal(1, "chl_cut: unknown Impl %0d", Impl);
    end
  endcase
endmodule
