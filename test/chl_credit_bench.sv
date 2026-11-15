// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// A `chl_credit_tx` and a `chl_credit_rx` with `NumCredits`, joined by a `chl_delay` of
// `FwdStages` on the link and one of `RetStages` on the credit return. The source numbers its
// items. First the source always offers and the sink always takes: after a warm-up, every window of
// `Windows` round trips must carry exactly `min(NumCredits, round trip)` items per round trip, so
// one per cycle with enough credits. Then source and sink are random. The items must come out in
// order, none lost; the bound checks catch an overflow. Raises `done_o` after `NumItems` items.

module chl_credit_bench #(
  parameter int unsigned FwdStages,
  parameter int unsigned RetStages,
  parameter int unsigned NumCredits,
  parameter int unsigned NumItems = 2000,
  /// Round trips measured.
  parameter int unsigned Windows  = 8
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  localparam int unsigned RoundTrip = chl_pkg::credit_round_trip(FwdStages, RetStages);
  localparam int unsigned PerTrip   = (NumCredits < RoundTrip) ? NumCredits : RoundTrip;

  typedef logic [15:0] item_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  item_t in_data, out_data;
  logic  tx_valid, rx_valid, rx_credit, tx_credit;
  item_t tx_data, rx_data;

  chl_credit_tx #(
    .data_t    (item_t),
    .NumCredits(NumCredits)
  ) i_tx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (in_valid),
    .ready_o (in_ready),
    .data_i  (in_data),
    .valid_o (tx_valid),
    .data_o  (tx_data),
    .credit_i(tx_credit)
  );

  chl_delay #(
    .data_t(item_t),
    .Stages(FwdStages)
  ) i_link (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(tx_valid),
    .data_i (tx_data),
    .valid_o(rx_valid),
    .data_o (rx_data)
  );

  chl_credit_rx #(
    .data_t    (item_t),
    .NumCredits(NumCredits)
  ) i_rx (
    .clk_i   (clk_i),
    .rst_ni  (rst_ni),
    .valid_i (rx_valid),
    .data_i  (rx_data),
    .valid_o (out_valid),
    .ready_i (out_ready),
    .data_o  (out_data),
    .credit_o(rx_credit)
  );

  // The credit return carries no data.
  logic unused_credit_data;

  chl_delay #(
    .data_t(logic),
    .Stages(RetStages)
  ) i_return (
    .clk_i  (clk_i),
    .rst_ni (rst_ni),
    .valid_i(rx_credit),
    .data_i (1'b0),
    .valid_o(tx_credit),
    .data_o (unused_credit_data)
  );

  // High while the source always offers and the sink always takes.
  logic saturate;

  // Source: offer the next numbered item, holding it until accepted; with random gaps once
  // `saturate` falls.
  int unsigned sent;
  logic        accepted;
  initial begin
    sent     = 0;
    in_valid = 1'b0;
    in_data  = '0;
    @(posedge rst_ni);
    while (sent < NumItems) begin
      @(posedge clk_i);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk_i);
      if (!in_valid || accepted) begin
        in_valid = (sent < NumItems) && (saturate || ($urandom_range(3) != 0));
        in_data  = item_t'(sent);
      end
    end
  end

  // Sink: always ready while saturated, random back-pressure after.
  initial begin
    out_ready = 1'b0;
    forever begin
      @(negedge clk_i);
      out_ready = saturate || ($urandom_range(3) != 0);
    end
  end

  // Throughput: count the items taken over `Windows` round trips after a warm-up.
  int unsigned taken;
  initial begin
    saturate = 1'b1;
    taken    = 0;
    @(posedge rst_ni);
    repeat (4 * RoundTrip) @(posedge clk_i);
    repeat (Windows * RoundTrip) begin
      @(posedge clk_i);
      if (in_valid && in_ready) taken++;
    end
    if (taken != Windows * PerTrip) begin
      $fatal(1, "%0d/%0d/%0d: %0d items in %0d round trips of %0d cycles, expected %0d", FwdStages,
             RetStages, NumCredits, taken, Windows, RoundTrip, Windows * PerTrip);
    end
    @(negedge clk_i);
    saturate = 1'b0;
  end

  // Every item must come out once, in order.
  int unsigned received;
  initial begin
    received = 0;
    done_o   = 1'b0;
    @(posedge rst_ni);
    while (received < NumItems) begin
      @(posedge clk_i);
      if (out_valid && out_ready) begin
        if (out_data != item_t'(received)) begin
          $fatal(1, "%0d/%0d/%0d: item %0d came out as %0d", FwdStages, RetStages, NumCredits,
                 received, out_data);
        end
        received++;
      end
    end
    if (saturate) $fatal(1, "%0d/%0d/%0d: items ran out while saturated", FwdStages, RetStages,
                         NumCredits);
    done_o = 1'b1;
  end
endmodule
