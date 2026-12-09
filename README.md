# chlotzli

*Chlötzli* (Swiss German): little building blocks.

A library of small, reusable SystemVerilog RTL cells.

## Conventions

- Modules are named `chl_<name>`, e.g. `chl_cut`.
- Shared types and functions live in `chl_pkg`.
- Modes and options are enums from `chl_pkg`, not `bit` parameters; a cell with several
  implementations takes an `Impl` enum.
- Parameters a caller must always choose, like widths and data types, have no default.
- A port that carries several items, one per stream or one per part of a wider item, is a packed
  array `data_t [N-1:0]` with item 0 in the low bits, so a caller's vectors connect to it directly.
  So `data_t` must be a packed type.
- Flip-flop macros are `` `CHL_* `` in `include/chlotzli/registers.svh`. They take plain signals
  only: next state is a named `_d` signal (and a load enable its own signal) computed with
  `assign` or `always_comb`, never an expression in the macro call.
- Parameter checks use `` `CHL_STATIC_ASSERT(name, cond, msg) `` from
  `include/chlotzli/assertions.svh`, which stops elaboration with `msg` unless `cond` holds.
- Run-time checks live outside the RTL, in `checks/`: one checker module per cell, attached to
  every instance with `bind`. They use `` `CHL_ASSERT `` and `` `CHL_ASSERT_STREAM `` from the same
  file. Every clocked stream cell checks that each stream it takes in keeps `valid` and its item
  until `ready`. Properties are boolean, checked at every clock edge: an implication is
  `!(a) || (b)`, as the proofs' yosys frontend takes no `|->`.
- Clocks are `clk_i`, active-low resets are `rst_ni`: asynchronous by default, synchronous with
  `CHL_SYNC_RESET` (see Use). `chl_sync`, and with it `chl_rst_sync`, resets asynchronously either
  way, with `` `CHL_FF_ARST ``.

## Cells

| Cell | Description |
|---|---|
| `chl_addr_decode` | Finds the rule whose range `FirstAddr[i]` to `LastAddr[i]` (both included) holds `addr_i`: `hit_o`, a one-hot `match_o` and its position `idx_o`, 0 on a miss. Rules are parameters, in any order and with gaps, but may not overlap, which elaboration checks. Two constant comparisons per rule and a `chl_onehot_to_bin`. Combinational. |
| `chl_arbiter` | Grants one of `NumReq` requests, offered as a valid/ready handshake. `Policy`: `ArbRoundRobin` (default; moves on only when a grant is used) or `ArbFixed` (lowest index wins). An unused grant holds while its request does. Log-depth `chl_find_first` trees. |
| `chl_arbiter_weighted` | Weighted round robin: like `chl_arbiter`, but a winner keeps its turn for up to `weight_i` used grants while it keeps requesting, so shares follow the weights. A weight of 0 counts as 1. Weights are read only when a grant is used. |
| `chl_cdc_fifo` | Valid/ready FIFO of `Depth` items (a power of two) from one clock domain to another. Gray-coded pointers cross through `chl_sync` chains of `SyncStages` flops; each side's count is safe for that side. No combinational path through it. |
| `chl_cdc_handshake` | Carries one item at a time of any `data_t` from one clock domain to another, valid/ready on both sides. A toggling request and acknowledge cross through `chl_sync`; the item holds in one register meanwhile. For values that cross now and then. |
| `chl_counter` | Up/down counter of `Width` bits that wraps: moves by `step_i` with `en_i`, in the direction `down_i` gives. `load_i` sets it to `d_i`, `clear_i` back to `ResetValue`, which wins. `overflow_o` flags a wrap, in the cycle it happens. |
| `chl_credit_counter` | Count of `NumCredits` credits, starting full: `take_i` uses and `give_i` returns any number per cycle, with `empty_o` and `full_o`. Checks that the count stays in range. `chl_credit_tx` uses it. |
| `chl_credit_delay` | Pipelines a credit link: `valid` and its item through `FwdStages` registers to the receiver, credits through `RetStages` back. Plain registers, no handshake; item registers load only with `valid` and have no reset. |
| `chl_credit_rx` | Receiving side of a credit link from `chl_credit_tx`: link items go into a `chl_fifo` of `NumCredits` slots and out as valid/ready; every item taken out sends a `credit_o` pulse back. Checks that the link never overflows it. |
| `chl_credit_tx` | Sending side of a credit link to `chl_credit_rx`: takes valid/ready items while its `chl_credit_counter` holds one of `NumCredits` credits and sends them on a link without `ready`; `credit_i` returns them. Pipeline link and return with `chl_credit_delay`; `chl_pkg::credit_round_trip` credits give full throughput. |
| `chl_cut` | Cuts all combinational paths of a valid/ready handshake at full throughput. `Impl`: `CutElastic` (default; two-entry ring, data never moved), `CutSkid` (output register, `data_o` straight from a flop), `CutBypass` (wires). |
| `chl_ecc_dec` | Decoder of `chl_ecc_enc`'s SECDED code: corrects one flipped bit of the code word (`single_o`), detects two (`double_o`), with the syndrome. Combinational. |
| `chl_ecc_enc` | SECDED encoder for `DataWidth` bits: the data in the low bits of the code word, check bits above, such as (39, 32) or (72, 64). A Hsiao code: odd-weight columns, no overall parity bit. Combinational. |
| `chl_fifo` | Valid/ready FIFO of `Depth` items with a `flush_i` and an item count. No combinational path between the handshakes; full throughput from `Depth = 2`; any `Depth`, power of two or not. |
| `chl_find_first` | Position of the first set bit, or clear bit with `Value = FindZero`, searching from the LSB or MSB (`Dir`). Log-depth tree; gives leading- and trailing-zero (or one) counts too. |
| `chl_lfsr` | Galois LFSR of `Width` bits for pseudo-random numbers and test patterns: steps with `en_i`, loads a nonzero `d_i` with `load_i`. Default `Taps` from `chl_pkg::lfsr_taps` give the full period of `2^Width - 1` for `Width` 2 to 64. One XOR per bit at most. |
| `chl_onehot_to_bin` | Position of the set bit of a one-hot `in_i`: one OR tree per bit of the position, no priority, so smaller and faster than `chl_find_first`. Zero gives 0; several set bits give the OR of their positions. |
| `chl_popcount` | Number of set bits of `in_i`, from 0 to `Width`. Log-depth tree of adders, each only as wide as its count. |
| `chl_rob` | Reorder buffer of `Depth` slots: a valid/ready allocation hands out slots in order with their index, results come back in any order on `NumWr` write ports without `ready`, and go out as valid/ready in allocation order, from the cycle after they are written. No combinational path through it; any `Depth`. Checks that each slot takes exactly one write. |
| `chl_rst_sync` | Reset for one clock domain from an active-low reset from anywhere: falls at once, without a clock, and rises only at the `Stages`-th `clk_i` edge after the release. A `chl_sync` shifting in a one. |
| `chl_sram_1r1w` | As `chl_sram_1rw`, on a `chl_tech_sram_1r1w`: a read port and a write port, both usable in every cycle, but not on the same address in one. |
| `chl_sram_1rw` | Single-port SRAM on a `chl_tech_sram_1rw`, with read data and `rvalid_o` exactly `Latency` cycles after a read, held until the next; no backpressure. `Ecc = SramEccSecded` stores every byte with `chl_ecc_enc` check bits, so byte writes stay single writes; a read corrects one flipped bit per byte and flags two. |
| `chl_stream_arbiter` | Merges `NumIn` valid/ready streams into one, choosing as `chl_arbiter` does (same `Policy`), with `idx_o` naming the source. Order per input is kept; a stalled output holds. `Impl`: `StreamArbTree` (default; the data passes through the choice tree, so it settles with the choice) or `StreamArbMux` (a `chl_arbiter`, then a mux on its index). Both choose the same. |
| `chl_stream_demux` | Sends each item of one valid/ready stream to the output `sel_i` names; `sel_i` holds with the item. A `sel_i` that names no output leaves the item waiting. Handshakes only, combinational. |
| `chl_stream_downsize` | Splits each item of the packed `data_i[Ratio-1:0]` into `Ratio` items, `data_i[0]` (the low bits) first, at one per cycle; the input is taken with its last part. Stores nothing but a `chl_counter`: the input holds its item meanwhile. |
| `chl_stream_fork` | Forks one valid/ready stream into `NumOut`: every output takes every item once, each in its own time; the input moves on once all have. No `valid_o` depends on a `ready_i`. Handshakes only; `data_i` goes to every output directly. |
| `chl_stream_join` | Joins `NumIn` valid/ready streams: an item goes out once every input offers one, and all inputs are taken together. Handshakes only, combinational. |
| `chl_stream_mux` | Passes on the valid/ready stream and data of the input `sel_i` names; the others wait. `sel_i` holds while the output waits. A `sel_i` that names no input offers nothing. Combinational. |
| `chl_stream_upsize` | Gathers every `Ratio` items into one packed `data_o[Ratio-1:0]`, the first in `data_o[0]` (the low bits). Holds the first `Ratio - 1` in registers and passes the last straight through, so the input runs at full throughput. No partial items. |
| `chl_stream_xbar` | Connects `NumIn` valid/ready streams to `NumOut`: each item goes to the output its `sel_i` names, and each output chooses among the inputs as `chl_stream_arbiter` does (same `Policy` and `Impl`), with `idx_o` naming the source. Outputs choose independently; order per input is kept. A `chl_stream_demux` per input, a `chl_stream_arbiter` per output. |
| `chl_sync` | Brings one bit into the `clk_i` domain through `Stages` flops (at least 2, no default), reset to `ResetValue`. One bit only; cross buses as Gray code or with a handshake. |

## Technology cells

The cells in `tech/`, `chl_tech_<name>`, are the ones a technology replaces with its own: clock
cells and SRAMs. Built from ordinary logic, a clock gate or multiplexer could glitch, and synthesis
would restructure it where clock-tree tools no longer find it; an SRAM built from flops costs many
times the area of a macro. Each cell is one file that holds the behaviour a replacement must keep,
and simulation and `just synth` use it as it is. A replacement keeps the ports and parameters too:
an SRAM builds the size asked for from its technology's macros, and stops elaboration on one it
cannot build.

| Cell | Description |
|---|---|
| `chl_tech_clk_buf` | `clk_o` is `clk_i`: a cell synthesis keeps, to define a generated clock on or to split a clock net at. |
| `chl_tech_clk_gate` | Clock gate: `clk_o` is `clk_i` while `en_i` or `test_en_i` is high, low otherwise. The enable is latched while `clk_i` is low, so only whole high phases pass. `test_en_i` is for scan test. |
| `chl_tech_clk_inv` | `clk_o` is `clk_i` inverted. |
| `chl_tech_clk_mux2` | `clk_o` is `clk1_i` while `sel_i` is high and `clk0_i` while it is low. Switches at once, so not glitch-free between running clocks. |
| `chl_tech_sram_1r1w` | Two-port SRAM of `NumWords` words of `DataWidth` bits: a read port and a write port with byte enables of `ByteWidth` bits, on one clock. A read and a write of the same address in one cycle are not allowed, which the checks flag. Otherwise as `chl_tech_sram_1rw`. |
| `chl_tech_sram_1rw` | Single-port SRAM of `NumWords` words of `DataWidth` bits: one port that reads or writes, with byte enables of `ByteWidth` bits. Read data comes the cycle after the read and holds until the next read. No reset; contents start undefined. |

The SRAMs also take `cfg_i` and give `status_o`, of the types `sram_cfg_t` and `sram_status_t` in
`chl_tech_pkg`: a technology's own settings and status, such as margins, sleep modes or repair
results. A technology defines them by replacing `chl_tech_pkg` along with its cells; the
behaviour's types hold one placeholder bit. Tie `cfg_i` to `chl_tech_pkg::SramCfgDefault` where
nothing is chosen. `chl_sram_1rw` and `chl_sram_1r1w` pass both through.

To replace them, the root package of a design defines modules, and `chl_tech_pkg`, of the same
names and ports, each in a file of its own, and names them in an override. Behind a feature, the override holds only while
the feature is on, so simulation can keep the behaviour:

```toml
[features]
asic = { sources = ["tech/asic/**"] }

[overrides]
chlotzli = ["chl_tech_*"]
```

astli takes a replacement only from the root package, so a cell from a technology's own package
needs a module there of the chlotzli name that instantiates it.

## Use

<!-- Up to x-release-please-end, release-please sets every version to the next release's. -->
<!-- x-release-please-start-version -->

```toml
[dependencies]
chlotzli = { git = "https://github.com/fischeti/chlotzli.git", version = "0.1.0" }
```

Two parts are features, off unless a dependent turns them on: `checks`, the run-time checks bound
into the cells, and `vip`, the testbench pieces below. Both are for simulation only. To have them
in every run, turn them on with the dependency:

```toml
[dependencies]
chlotzli = { git = "https://github.com/fischeti/chlotzli.git", version = "0.1.0", features = ["checks", "vip"] }
```

To keep them out of the runs that must not have them, such as synthesis, turn them on from a
feature of your own instead, and leave the dependency plain:

```toml
[dependencies]
chlotzli = { git = "https://github.com/fischeti/chlotzli.git", version = "0.1.0" }

[features]
sim = { dependencies = ["chlotzli/checks", "chlotzli/vip"] }
```

<!-- x-release-please-end -->

A package's own runs turn on its `default` features, and `[test] features` turns features on for
its tests alone, so naming `sim` there keeps both parts out of every other top, such as one for
synthesis; `--no-features` turns both off. A package cannot name chlotzli in both
`[dependencies]` and `[dev-dependencies]`, so one that uses the cells takes the testbench pieces in
one of these two ways too. Without astli, add `checks/` and `vip/` to the simulation file list
only.

The cells reset asynchronously. For synchronous resets, define `CHL_SYNC_RESET` in every top that
uses them, as astli takes defines from a top's table or `-D`; the clock must then run during reset.
`chl_sync` and `chl_rst_sync` stay asynchronous, as they must reset without a clock.

```toml
[top.my_soc]
defines = { CHL_SYNC_RESET = "1" }
```

### Testbench pieces

The `vip` feature brings the pieces chlotzli's own tests are built from, in `vip/`:

| Piece | Description |
|---|---|
| `chl_tb_clk_rst` | A free-running clock of `HalfPeriod` nanoseconds per edge, starting after `Offset` nanoseconds, and an active-low reset that rises at the falling edge after `ResetCycles` rising edges. With `MaxCycles` above 0, fails a simulation that runs longer. |
| `chl_tb_stream_scoreboard` | Watches `NumIn` valid/ready streams into a design and `NumOut` out of it, and fails the simulation unless every item that comes out is the oldest one not yet out from the input its `out_idx_i` names. Compares any packed `data_t`; `count_o` counts the items still inside. |
| `chl_tb_stream_source` | Offers `NumItems` items of any `data_t` on a valid/ready stream, with random gaps, `valid_percent_i` in 100 per cycle where one is due, and keeps to the valid/ready rule. Samples at the rising edge and drives at the falling edge; `count_o` counts the items taken, so `data_i` can number them. |
| `chl_tb_stream_sink` | Random back-pressure on a valid/ready stream: ready with a chance of `ready_percent_i` in 100 per cycle, with a count of the items taken. Checks nothing; put `` `CHL_ASSERT_STREAM `` next to it for the valid/ready rule. |

The pieces have their own time unit, 1 ns with a precision of 1 ps, so their times mean the same in
any test. Verilator flags modules without one next to them (`TIMESCALEMOD`), which stops the build
unless warnings are not fatal. Give those modules a default, as this package does in its profiles:

```toml
[profile.dev.verilator]
args = ["--timescale", "1ns/1ps"]
```

## Development

Needs [astli](https://astli.dev/) 0.8 or later, Verilator 5 and `just`.
`just synth` also needs [yosys](https://yosyshq.net/yosys/) with its SystemVerilog frontend
sv-elab (`read_slang`), as in YosysHQ's [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build);
Homebrew's yosys is built without it. `just synth` runs `yosys` from `PATH`, or the command in `CHL_YOSYS`:

```sh
export CHL_YOSYS=~/.local/opt/oss-cad-suite/bin/yosys  # an unpacked OSS CAD Suite
export CHL_YOSYS="yosys -m slang"                       # a yosys with the yosys-slang plugin
```

`just formal` needs [SymbiYosys](https://github.com/YosysHQ/sby) (`sby`) with such a yosys and
its solvers, all in OSS CAD Suite. It runs `sby` from `PATH`, or the command in `CHL_SBY`:

```sh
export CHL_SBY=~/.local/opt/oss-cad-suite/bin/sby
```

```sh
just lint        # format check, lint, design check, every test's points included
just test        # build and run every test
just test fifo   # only the tests whose name contains `fifo`
just test --exact 'tb_chl_fifo[Depth=8]' --nocapture -- +foo  # one point, its output, plusargs
just synth       # synthesize every cell from syn/, without the checks
just formal      # prove every harness in formal/
just formal fifo # only the proofs whose task name contains `fifo`
just reset=sync test  # any of these with synchronous resets, or with CHL_RESET=sync
```

Each cell has one test in `test/`, `tb_<cell>`, a module marked `(* astli_test *)` that `astli test`
finds by itself. It sweeps the cell's parameters with `astli_sweep` on parameters declared in its
body, and builds and runs once per point, such as `tb_chl_fifo[Depth=8]`. A test whose parameters
change together sweeps an enum that names each configuration, as in
`tb_chl_arbiter[Config=FixedNonPow2]`, and reads its values from a table with a row per member, so
`astli test Fixed` selects by name. A test passes when it reaches `$finish` without an error.
`astli test --list` names every point, and a failure prints the command that repeats it. A new
test needs no entry anywhere else, and neither does a new top in `syn/`, which `just lint` and
`just synth` find there.

Some cells also have a proof in `formal/`: a harness `fv_<cell>`, which drives the cell with free
inputs, takes the rules on them as given with `` `CHL_ASSUME `` and `` `CHL_ASSUME_STREAM ``, and
asserts what the cell must do, often against a model, with `` `CHL_COVER `` for the cases a proof
must reach. Unlike a test, it holds for every input sequence. `formal/chlotzli.sby` runs each
harness once per configuration, as a task such as `fifo_d3` that names its harness, its
configuration and its kind of proof; a new harness needs tasks there. A failure leaves a
counterexample as `trace.vcd` in the task's directory under `.astli/formal/`. The proofs leave the
checks in `checks/` out: yosys-slang cannot resolve a type parameter passed through `bind`.

`just synth` fails on latches, logic loops and multiply driven nets, and on concurrent assertions
in `rtl/`, which sv-elab rejects; run-time checks belong in `checks/`. A latch that is meant, as in
`chl_tech_clk_gate`, is an `always_latch` marked `(* chl_latch *)`. It is not part of CI; a
pre-push hook runs it instead.

Commits run the hooks in `.pre-commit-config.yaml` (formatting, lint, design check,
[REUSE](https://reuse.software/) licensing, typos, the workflows' lint and actions lockfile, and a
[conventional commit](https://www.conventionalcommits.org/) message), and a push runs `just synth`
when `rtl/`, `tech/`, `syn/`, `include/` or `astli.toml` changed. CI runs the commit hooks again on
every file, but for the astli ones, which `just lint` covers. Install them once with
[prek](https://github.com/j178/prek) or pre-commit, and again after the hook types change:

```sh
prek install
gh extension install github/gh-actions-lock
```

CI runs every action at the commit `.github/workflows/actions.lock` records. After changing a
`uses:` line, run `gh actions-lock` to update it; Dependabot's updates of the actions do so
themselves, as they update the hooks' `rev`s in `.pre-commit-config.yaml`.

## License

Licensed under the [Solderpad Hardware License v2.1](https://solderpad.org/licenses/SHL-2.1/), a
wraparound of the Apache License 2.0; you may instead use it under Apache-2.0. See
[LICENSE](LICENSE). The repository follows the [REUSE](https://reuse.software/) specification: every
file states its copyright and license, and the license texts are in `LICENSES/`.
