// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_join` with a random source per input and a random sink. Each source numbers its
// items. Every cycle `valid_o` and every `ready_o` must match the join rule exactly, and every item
// that goes out must pair item `n` of every input. Raises `done_o` after `NumItems` items.

module chl_stream_join_bench #(
  parameter int unsigned NumIn,
  parameter int unsigned NumItems = 2000
) (
  input  logic clk_i,
  input  logic rst_ni,
  output logic done_o
);
  logic [NumIn-1:0] in_valid, in_ready;
  logic             out_valid, out_ready;

  chl_stream_join #(
    .NumIn(NumIn)
  ) i_dut (
    .valid_i(in_valid),
    .ready_o(in_ready),
    .valid_o(out_valid),
    .ready_i(out_ready)
  );

  // Number of the item each input offers.
  int unsigned seqs[NumIn];

  // Sources: offer the next numbered item, with random gaps; hold it until accepted.
  for (genvar i = 0; i < NumIn; i++) begin : gen_source
    int unsigned sent, seq;
    logic        valid, accepted;

    assign in_valid[i] = valid;
    assign seqs[i]     = seq;

    initial begin
      sent  = 0;
      seq   = 0;
      valid = 1'b0;
      @(posedge rst_ni);
      forever begin
        @(posedge clk_i);
        accepted = valid && in_ready[i];
        if (accepted) sent++;
        @(negedge clk_i);
        if (!valid || accepted) begin
          valid = ($urandom_range(3) != 0);
          seq   = sent;
        end
      end
    end
  end

  // Sink: random back-pressure.
  initial begin
    out_ready = 1'b0;
    forever begin
      @(negedge clk_i);
      out_ready = ($urandom_range(3) != 0);
    end
  end

  // Items that went out.
  int unsigned joined;

  initial begin
    joined = 0;
    done_o = 1'b0;
    @(posedge rst_ni);
    while (joined < NumItems) begin
      @(posedge clk_i);
      if (out_valid != (&in_valid)) begin
        $fatal(1, "NumIn %0d: valid_o %0b for valid_i %b", NumIn, out_valid, in_valid);
      end
      if (in_ready != {NumIn{out_valid && out_ready}}) begin
        $fatal(1, "NumIn %0d: ready_o %b, valid_o %0b, ready_i %0b", NumIn, in_ready, out_valid,
               out_ready);
      end
      if (out_valid && out_ready) begin
        for (int unsigned i = 0; i < NumIn; i++) begin
          if (seqs[i] != joined) begin
            $fatal(1, "NumIn %0d: item %0d paired item %0d of input %0d", NumIn, joined, seqs[i],
                   i);
          end
        end
        joined++;
      end
    end
    done_o = 1'b1;
  end
endmodule
