// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_tech_sram_1rw` against a model, with random reads, writes of random bytes, and idle
// cycles. In every cycle, `rdata_o` must show the word of the last read, as it was then, and so hold
// through writes and idle cycles. Only bits that were written are compared, as the contents start
// undefined. The sizes cover a single word, whole-word writes of an odd width, and bytes in a
// depth that is no power of two. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_tech_sram_1rw;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// One word of two bytes.
    SingleWord,
    /// Whole-word writes of an odd width.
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
      '{64, 13, 13}, // WholeWords
      '{37, 32, 8}   // Bytes
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned NumWords  = Cfg.num_words;
  localparam int unsigned DataWidth = Cfg.data_width;
  localparam int unsigned ByteWidth = Cfg.byte_width;
  localparam int unsigned NumBytes  = DataWidth / ByteWidth;
  localparam int unsigned AddrWidth = chl_pkg::idx_width(NumWords);

  typedef logic [DataWidth-1:0] data_t;

  logic clk;

  chl_tb_clk_rst i_clk_rst (
    .clk_o (clk),
    .rst_no()
  );

  logic req, we;
  logic [AddrWidth-1:0] addr;
  data_t wdata, rdata;
  logic [NumBytes-1:0] be;

  chl_tech_sram_1rw #(
    .NumWords (NumWords),
    .DataWidth(DataWidth),
    .ByteWidth(ByteWidth)
  ) i_dut (
    .clk_i   (clk),
    .cfg_i   (chl_tech_pkg::SramCfgDefault),
    .status_o(),
    .req_i   (req),
    .we_i    (we),
    .addr_i  (addr),
    .wdata_i (wdata),
    .be_i    (be),
    .rdata_o (rdata)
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
    known = '0;
    req   = 1'b0;
    for (int unsigned n = 0; n < NumCycles; n++) begin
      @(negedge clk);
      if ((rdata & known) != (expected & known)) begin
        $fatal(1, "rdata_o %h, expected %h in the bits %h", rdata, expected, known);
      end
      req   = ($urandom_range(3) != 0);
      we    = ($urandom_range(1) == 0);
      addr  = AddrWidth'($urandom_range(NumWords - 1));
      wdata = random_data();
      be    = NumBytes'($urandom());
      @(posedge clk);
      if (req && !we) begin
        expected = model[addr];
        known    = written[addr];
      end
      if (req && we) begin
        for (int unsigned b = 0; b < NumBytes; b++) begin
          if (be[b]) begin
            model[addr][b*ByteWidth +: ByteWidth]   = wdata[b*ByteWidth +: ByteWidth];
            written[addr][b*ByteWidth +: ByteWidth] = '1;
          end
        end
      end
    end
    $finish;
  end
endmodule
