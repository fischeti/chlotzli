// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_stream_join` with a random source per input and a random sink. Each source numbers its
// items. Every cycle `valid_o` and every `ready_o` must match the join rule exactly, and every item
// that goes out must pair item `n` of every input. Passes after `NumItems` items.

(* astli_test *)
module tb_chl_stream_join;
  (* astli_sweep = "1, 3" *)
  parameter int unsigned NumIn = 1;
  parameter int unsigned NumItems = 2000;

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

  // Sources: numbered items, with random gaps. Items taken per input, and the number of the item
  // each input offers.
  int unsigned sent[NumIn], seqs[NumIn];

  for (genvar i = 0; i < NumIn; i++) begin : gen_source
    chl_tb_stream_source #(
      .data_t  (int unsigned),
      .NumItems(NumItems)
    ) i_source (
      .clk_i          (clk),
      .rst_ni         (rst_n),
      .valid_percent_i(75),
      .data_i         (sent[i]),
      .valid_o        (in_valid[i]),
      .ready_i        (in_ready[i]),
      .data_o         (seqs[i]),
      .count_o        (sent[i])
    );
  end

  // Sink: random back-pressure.
  chl_tb_stream_sink i_sink (
    .clk_i          (clk),
    .rst_ni         (rst_n),
    .ready_percent_i(75),
    .valid_i        (out_valid),
    .ready_o        (out_ready),
    .count_o        ()
  );

  // Items that went out.
  int unsigned joined;

  initial begin
    joined = 0;
    done   = 1'b0;
    @(posedge rst_n);
    while (joined < NumItems) begin
      @(posedge clk);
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
    done = 1'b1;
  end

  initial begin
    wait (done);
    $finish;
  end
endmodule
