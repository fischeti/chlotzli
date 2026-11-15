// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// A `chl_credit_tx` and a `chl_credit_rx` with `NumCredits`, joined by a `chl_credit_delay`
// with `FwdStages` on the link and `RetStages` on the credit return. The source numbers its
// items. First the source always offers and the sink always takes: after a warm-up, every window of
// `Windows` round trips must carry exactly `min(NumCredits, round trip)` items per round trip, so
// one per cycle with enough credits. Then source and sink are random. The items must come out in
// order, none lost; the bound checks catch an overflow. Passes after `NumItems` items, and fails if
// that takes more than `MaxCycles` cycles. Each number of link and return stages runs with just
// enough credits for full throughput, with a credit less, and with a single credit.

(* astli_test *)
module tb_chl_credit;
  typedef enum int unsigned {
    /// Just enough for full throughput, `chl_pkg::credit_round_trip`.
    FullRate,
    /// A credit less than that.
    OneShort,
    /// A single credit.
    Single
  } credits_e;

  /// The stages on the link and the return the test runs at, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// No stages either way.
    NoStages,
    /// A stage on the link only.
    FwdOnly,
    /// A stage on the return only.
    RetOnly,
    /// More stages on the return than on the link.
    RetLonger,
    /// More stages on the link than on the return.
    FwdLonger,
    /// As many stages each way.
    Balanced
  } delay_e;

  (* astli_sweep *)
  parameter delay_e Delay = NoStages;
  (* astli_sweep *)
  parameter credits_e Credits = FullRate;
  parameter int unsigned NumItems  = 2000;
  /// Round trips measured.
  parameter int unsigned Windows   = 8;
  parameter int unsigned MaxCycles = 200_000;

  typedef struct packed {
    int unsigned fwd_stages;
    int unsigned ret_stages;
  } cfg_t;

  // A row per member of `delay_e`, in its order.
  localparam cfg_t Cfgs[Delay.num()] = '{
      '{0, 0}, // NoStages
      '{1, 0}, // FwdOnly
      '{0, 1}, // RetOnly
      '{2, 3}, // RetLonger
      '{4, 1}, // FwdLonger
      '{3, 3}  // Balanced
  };
  localparam cfg_t Cfg = Cfgs[Delay];

  localparam int unsigned FwdStages  = Cfg.fwd_stages;
  localparam int unsigned RetStages  = Cfg.ret_stages;
  localparam int unsigned RoundTrip  = chl_pkg::credit_round_trip(FwdStages, RetStages);
  localparam int unsigned NumCredits = (Credits == FullRate) ? RoundTrip :
                                       (Credits == OneShort) ? RoundTrip - 1 :
                                       1;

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
  localparam int unsigned PerTrip = (NumCredits < RoundTrip) ? NumCredits : RoundTrip;

  typedef logic [15:0] item_t;

  logic  in_valid, in_ready, out_valid, out_ready;
  item_t in_data, out_data;
  logic  tx_valid, rx_valid, rx_credit, tx_credit;
  item_t tx_data, rx_data;

  chl_credit_tx #(
    .data_t    (item_t),
    .NumCredits(NumCredits)
  ) i_tx (
    .clk_i   (clk),
    .rst_ni  (rst_n),
    .valid_i (in_valid),
    .ready_o (in_ready),
    .data_i  (in_data),
    .valid_o (tx_valid),
    .data_o  (tx_data),
    .credit_i(tx_credit)
  );

  chl_credit_delay #(
    .data_t   (item_t),
    .FwdStages(FwdStages),
    .RetStages(RetStages)
  ) i_link (
    .clk_i   (clk),
    .rst_ni  (rst_n),
    .valid_i (tx_valid),
    .data_i  (tx_data),
    .credit_o(tx_credit),
    .valid_o (rx_valid),
    .data_o  (rx_data),
    .credit_i(rx_credit)
  );

  chl_credit_rx #(
    .data_t    (item_t),
    .NumCredits(NumCredits)
  ) i_rx (
    .clk_i   (clk),
    .rst_ni  (rst_n),
    .valid_i (rx_valid),
    .data_i  (rx_data),
    .valid_o (out_valid),
    .ready_i (out_ready),
    .data_o  (out_data),
    .credit_o(rx_credit)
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
    @(posedge rst_n);
    while (sent < NumItems) begin
      @(posedge clk);
      accepted = in_valid && in_ready;
      if (accepted) sent++;
      @(negedge clk);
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
      @(negedge clk);
      out_ready = saturate || ($urandom_range(3) != 0);
    end
  end

  // Throughput: count the items taken over `Windows` round trips after a warm-up.
  int unsigned taken;
  initial begin
    saturate = 1'b1;
    taken    = 0;
    @(posedge rst_n);
    repeat (4 * RoundTrip) @(posedge clk);
    repeat (Windows * RoundTrip) begin
      @(posedge clk);
      if (in_valid && in_ready) taken++;
    end
    if (taken != Windows * PerTrip) begin
      $fatal(1, "%0d/%0d/%0d: %0d items in %0d round trips of %0d cycles, expected %0d", FwdStages,
             RetStages, NumCredits, taken, Windows, RoundTrip, Windows * PerTrip);
    end
    @(negedge clk);
    saturate = 1'b0;
  end

  // Every item must come out once, in order.
  int unsigned received;
  initial begin
    received = 0;
    done     = 1'b0;
    @(posedge rst_n);
    while (received < NumItems) begin
      @(posedge clk);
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
    done = 1'b1;
  end
  initial begin
    wait (done);
    $finish;
  end

  initial begin
    repeat (MaxCycles) @(posedge clk);
    $fatal(1, "still running after %0d cycles", MaxCycles);
  end
endmodule
