// Copyright 2026 Tim Fischer
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

// One `chl_sram_1r1w` against a model, with random reads and writes of random bytes, each in three
// cycles out of four and so often together, but never of the same address in one cycle.
// `rvalid_o` must come exactly `Latency` cycles after each read, with the word as it was at the
// read; `rdata_o` and the flags must hold until the next. With ECC, one or two bits of a stored
// byte flip now and then, through the behavioural `chl_tech_sram_1r1w` below: a byte with one is
// corrected and raises `ecc_single_o`, a byte with two raises `ecc_double_o`, until a write
// replaces it. Only bits that were written are compared, and the flags only for words written
// whole, as the contents start undefined. The configurations cover no ECC, ECC on whole words and
// on bytes, and latencies from 1 to 4. Passes after `NumCycles` cycles.

(* astli_test *)
module tb_chl_sram_1r1w;
  /// The configurations the test runs, a row of `Cfgs` each.
  typedef enum int unsigned {
    /// Bytes without ECC, in a depth that is no power of two, with a register after the SRAM.
    Plain,
    /// ECC on whole words, read straight from the SRAM.
    EccWord,
    /// ECC on every byte, with a register after the SRAM and one after the decoder.
    EccBytes,
    /// ECC on whole words of an odd width, with registers after the decoder too.
    Deep
  } config_e;

  (* astli_sweep *)
  parameter config_e Config = Plain;
  parameter int unsigned NumCycles = 5000;

  typedef struct packed {
    int unsigned        num_words;
    int unsigned        data_width;
    int unsigned        byte_width;
    chl_pkg::sram_ecc_e ecc;
    int unsigned        latency;
  } cfg_t;

  // A row per member of `config_e`, in its order.
  localparam cfg_t Cfgs[Config.num()] = '{
      '{37, 32, 8, chl_pkg::SramEccNone, 2},    // Plain
      '{64, 32, 32, chl_pkg::SramEccSecded, 1}, // EccWord
      '{37, 16, 8, chl_pkg::SramEccSecded, 3},  // EccBytes
      '{16, 13, 13, chl_pkg::SramEccSecded, 4}  // Deep
  };
  localparam cfg_t Cfg = Cfgs[Config];

  localparam int unsigned        NumWords  = Cfg.num_words;
  localparam int unsigned        DataWidth = Cfg.data_width;
  localparam int unsigned        ByteWidth = Cfg.byte_width;
  localparam chl_pkg::sram_ecc_e Ecc       = Cfg.ecc;
  localparam int unsigned        Latency   = Cfg.latency;
  localparam int unsigned        NumBytes  = DataWidth / ByteWidth;
  localparam int unsigned        AddrWidth = chl_pkg::idx_width(NumWords);
  localparam bit          HasEcc    = (Ecc == chl_pkg::SramEccSecded);
  // Bits of a stored byte, with its check bits.
  localparam int unsigned GranWidth = chl_pkg::sram_code_width(DataWidth, ByteWidth, Ecc) /
                                      NumBytes;

  typedef logic [DataWidth-1:0] data_t;
  typedef logic [AddrWidth-1:0] addr_t;

  // A read: the word it must return, which of its bits are defined, the flags if they are, and the
  // cycle its word comes in.
  typedef struct {
    int unsigned due;
    data_t       data;
    data_t       known;
    logic        flags_known;
    logic        err_single;
    logic        err_double;
  } read_t;

  logic clk, rst_n;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  logic  rd_req, wr_req, rvalid, ecc_single, ecc_double;
  addr_t rd_addr, wr_addr;
  data_t wdata, rdata;
  logic [NumBytes-1:0] be;

  chl_sram_1r1w #(
    .NumWords (NumWords),
    .DataWidth(DataWidth),
    .ByteWidth(ByteWidth),
    .Ecc      (Ecc),
    .Latency  (Latency)
  ) i_dut (
    .clk_i       (clk),
    .cfg_i       (chl_tech_pkg::SramCfgDefault),
    .status_o    (),
    .rst_ni      (rst_n),
    .rd_req_i    (rd_req),
    .rd_addr_i   (rd_addr),
    .rvalid_o    (rvalid),
    .rdata_o     (rdata),
    .ecc_single_o(ecc_single),
    .ecc_double_o(ecc_double),
    .wr_req_i    (wr_req),
    .wr_addr_i   (wr_addr),
    .wdata_i     (wdata),
    .be_i        (be)
  );

  function automatic data_t random_data();
    return data_t'({$urandom(), $urandom(), $urandom()});
  endfunction

  // Model: the contents, which of their bits were written, and how many bits of each stored byte
  // are flipped.
  data_t       model[NumWords];
  data_t       written[NumWords];
  int unsigned flips[NumWords][NumBytes];

  // One or two flipped bits in the stored byte `b` of word `a`, which must be written and whole.
  task automatic flip(addr_t a, int unsigned b);
    int unsigned num = ($urandom_range(2) == 0) ? 2 : 1;
    int unsigned first = $urandom_range(GranWidth - 1);
    i_dut.i_sram.mem_q[a][b*GranWidth+first] ^= 1'b1;
    if (num == 2) begin
      i_dut.i_sram.mem_q[a][b*GranWidth+(first+1+$urandom_range(GranWidth-2))%GranWidth] ^= 1'b1;
    end
    flips[a][b] = num;
  endtask

  initial begin
    read_t pending[$];
    read_t last, r;
    automatic int unsigned cycle = 0;
    addr_t       a;
    int unsigned b;

    foreach (written[i]) written[i] = '0;
    foreach (flips[i, j]) flips[i][j] = 0;
    last = '{due: 0, data: '0, known: '0, flags_known: !HasEcc, err_single: 1'b0, err_double: 1'b0};
    rd_req = 1'b0;
    wr_req = 1'b0;
    rst_n  = 1'b0;
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    for (int unsigned n = 0; n < NumCycles; n++) begin
      if (rvalid != ((pending.size() != 0) && (pending[0].due == cycle))) begin
        $fatal(1, "rvalid_o %0b in cycle %0d", rvalid, cycle);
      end
      if (rvalid) last = pending.pop_front();
      if ((rdata & last.known) != (last.data & last.known)) begin
        $fatal(1, "rdata_o %h, expected %h in the bits %h", rdata, last.data, last.known);
      end
      if (last.flags_known &&
          ((ecc_single != last.err_single) || (ecc_double != last.err_double))) begin
        $fatal(1, "flags err_single %0b err_double %0b, expected %0b %0b", ecc_single, ecc_double,
               last.err_single, last.err_double);
      end
      // Now and then, flip bits of a stored byte that is written and whole.
      if (HasEcc && ($urandom_range(7) == 0)) begin
        a = addr_t'($urandom_range(NumWords - 1));
        b = $urandom_range(NumBytes - 1);
        if ((written[a][b*ByteWidth +: ByteWidth] == '1) && (flips[a][b] == 0)) flip(a, b);
      end
      wr_req  = ($urandom_range(3) != 0);
      wr_addr = addr_t'($urandom_range(NumWords - 1));
      wdata   = random_data();
      be      = NumBytes'($urandom());
      rd_req  = ($urandom_range(3) != 0);
      rd_addr = addr_t'($urandom_range(NumWords - 1));
      // Never the address written in the same cycle.
      if (wr_req && rd_req && (rd_addr == wr_addr)) begin
        rd_addr = addr_t'((int'(wr_addr) + 1 + $urandom_range(NumWords - 2)) % NumWords);
      end
      @(posedge clk);
      cycle++;
      if (rd_req) begin
        r = '{
            due:         cycle + Latency - 1,
            data:        model[rd_addr],
            known:       written[rd_addr],
            flags_known: !HasEcc || (written[rd_addr] == '1),
            err_single:  1'b0,
            err_double:  1'b0
        };
        for (int unsigned j = 0; j < NumBytes; j++) begin
          if (flips[rd_addr][j] == 1) r.err_single = 1'b1;
          if (flips[rd_addr][j] == 2) begin
            r.err_double = 1'b1;
            r.known[j*ByteWidth +: ByteWidth] = '0;
          end
        end
        pending.push_back(r);
      end
      if (wr_req) begin
        for (int unsigned j = 0; j < NumBytes; j++) begin
          if (be[j]) begin
            model[wr_addr][j*ByteWidth +: ByteWidth]   = wdata[j*ByteWidth +: ByteWidth];
            written[wr_addr][j*ByteWidth +: ByteWidth] = '1;
            flips[wr_addr][j] = 0;
          end
        end
      end
      @(negedge clk);
    end
    $finish;
  end
endmodule
