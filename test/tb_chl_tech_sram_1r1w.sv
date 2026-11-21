// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_tech_sram_1r1w` against a model, with random reads and writes of random bytes, each in
// three cycles out of four and so often together, but never of the same address in one cycle. In
// every cycle, `rdata_o` must show the word of the last read, as it was then, and so hold through
// cycles without one; a word written is read back from the next cycle. Only bits that were written
// are compared, as the contents start undefined. The sizes cover a single word, whole-word writes
// of a width over 64, and bytes in a depth that is no power of two. Passes after `NumCycles`
// cycles.

(* astli_test *)
module tb_chl_tech_sram_1r1w;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// One word of two bytes, so reads and writes take turns.
    SingleWord,
    /// Whole-word writes of a width over 64.
    WholeWords,
    /// Bytes, in a depth that is no power of two.
    Bytes
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = SingleWord;
  parameter int unsigned NumCycles = 5000;

  typedef struct packed {
    int unsigned num_words;
    int unsigned data_width;
    int unsigned byte_width;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{1, 8, 4},    // SingleWord
      '{48, 72, 72}, // WholeWords
      '{37, 32, 8}   // Bytes
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned NumWords  = Cfg.num_words;
  localparam int unsigned DataWidth = Cfg.data_width;
  localparam int unsigned ByteWidth = Cfg.byte_width;
  localparam int unsigned NumBytes  = DataWidth / ByteWidth;
  localparam int unsigned AddrWidth = chl_pkg::idx_width(NumWords);

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [AddrWidth-1:0] addr_t;

  logic clk;

  chl_tb_clk_rst i_clk_rst (
    .clk_o (clk),
    .rst_no()
  );

  logic  rd_req, wr_req;
  addr_t rd_addr, wr_addr;
  data_t wdata, rdata;
  logic [NumBytes-1:0] be;

  chl_tech_sram_1r1w #(
    .NumWords (NumWords),
    .DataWidth(DataWidth),
    .ByteWidth(ByteWidth)
  ) i_dut (
    .clk_i    (clk),
    .cfg_i    (chl_tech_pkg::SramCfgDefault),
    .status_o (),
    .rd_req_i (rd_req),
    .rd_addr_i(rd_addr),
    .rdata_o  (rdata),
    .wr_req_i (wr_req),
    .wr_addr_i(wr_addr),
    .wdata_i  (wdata),
    .be_i     (be)
  );

  function automatic data_t random_data();
    return data_t'({$urandom(), $urandom(), $urandom()});
  endfunction

  // Model: the contents, which of their bits were written, and the word of the last read with
  // its written bits.
  data_t model[NumWords];
  data_t written[NumWords];
  data_t expected, known;

  initial begin
    foreach (written[i]) written[i] = '0;
    known  = '0;
    rd_req = 1'b0;
    wr_req = 1'b0;
    for (int unsigned n = 0; n < NumCycles; n++) begin
      @(negedge clk);
      if ((rdata & known) != (expected & known)) begin
        $fatal(1, "rdata_o %h, expected %h in the bits %h", rdata, expected, known);
      end
      wr_req  = ($urandom_range(3) != 0);
      wr_addr = addr_t'($urandom_range(NumWords - 1));
      wdata   = random_data();
      be      = NumBytes'($urandom());
      rd_req  = ($urandom_range(3) != 0);
      rd_addr = addr_t'($urandom_range(NumWords - 1));
      // Never the address written in the same cycle: another one, or no read with a single word.
      if (wr_req && rd_req && (rd_addr == wr_addr)) begin
        if (NumWords == 1) begin
          rd_req = 1'b0;
        end else begin
          rd_addr = addr_t'((int'(wr_addr) + 1 + $urandom_range(NumWords - 2)) % NumWords);
        end
      end
      @(posedge clk);
      if (rd_req) begin
        expected = model[rd_addr];
        known    = written[rd_addr];
      end
      if (wr_req) begin
        for (int unsigned b = 0; b < NumBytes; b++) begin
          if (be[b]) begin
            model[wr_addr][b*ByteWidth +: ByteWidth]   = wdata[b*ByteWidth +: ByteWidth];
            written[wr_addr][b*ByteWidth +: ByteWidth] = '1;
          end
        end
      end
    end
    $finish;
  end
endmodule
