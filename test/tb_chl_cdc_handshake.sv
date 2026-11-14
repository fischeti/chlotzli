// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// Testbench for `chl_cdc_handshake`: runs one bench per configuration, in parallel, each with its
// own pair of clocks: a fast source into a slow destination, the reverse, nearly equal rates, and
// very unequal rates both ways, with two and three synchronizer stages.

module tb_chl_cdc_handshake;
  localparam int unsigned NumBenches             = 5;
  localparam int unsigned SyncStages[NumBenches] = '{2, 2, 3, 2, 3};
  // Half periods; multiples of 5, so with the destination clock 3 later no edges meet.
  localparam int unsigned SrcHalves[NumBenches]  = '{20, 50, 50, 15, 120};
  localparam int unsigned DstHalves[NumBenches]  = '{50, 20, 45, 120, 15};

  logic [NumBenches-1:0] done;

  for (genvar i = 0; i < NumBenches; i++) begin : gen_bench
    chl_cdc_handshake_bench #(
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
