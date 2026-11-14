// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_cdc_fifo`: runs one bench per configuration, in parallel, each with its own
// pair of clocks: a fast source into a slow destination, the reverse, nearly equal rates, and a
// very slow destination, over several depths and synchronizer lengths.

module tb_chl_cdc_fifo;
  localparam int unsigned NumBenches             = 6;
  localparam int unsigned Depths[NumBenches]     = '{2, 4, 8, 16, 4, 8};
  localparam int unsigned SyncStages[NumBenches] = '{2, 2, 3, 2, 3, 2};
  // Half periods; multiples of 5, so with the destination clock 3 later no edges meet.
  localparam int unsigned SrcHalves[NumBenches]  = '{50, 35, 50, 20, 45, 50};
  localparam int unsigned DstHalves[NumBenches]  = '{35, 50, 45, 115, 20, 50};

  logic [NumBenches-1:0] done;

  for (genvar i = 0; i < NumBenches; i++) begin : gen_bench
    chl_cdc_fifo_bench #(
      .Depth     (Depths[i]),
      .SyncStages(SyncStages[i]),
      .SrcHalf   (SrcHalves[i]),
      .DstHalf   (DstHalves[i])
    ) i_bench (
      .done_o(done[i])
    );
  end

  initial begin
    wait (&done);
    $display("PASS: all configurations");
    $finish;
  end
endmodule
