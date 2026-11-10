# chlotzli

*Chlötzli* (Swiss German): little building blocks.

A library of small, reusable SystemVerilog RTL cells.

## Conventions

- Modules are named `chl_<name>`, e.g. `chl_cut`.
- Shared types and functions live in `chl_pkg`.
- Modes and options are enums from `chl_pkg`, not `bit` parameters; a cell with several
  implementations takes an `Impl` enum.
- Parameters a caller must always choose, like widths and data types, have no default.
- Flip-flop macros are `` `CHL_* `` in `include/chlotzli/registers.svh`. They take plain signals
  only: next state is a named `_d` signal (and a load enable its own signal) computed with
  `assign` or `always_comb`, never an expression in the macro call.
- Clocks are `clk_i`, active-low asynchronous resets are `rst_ni`.

## Cells

| Cell | Description |
|---|---|
| `chl_cut` | Cuts all combinational paths of a valid/ready handshake at full throughput. `Impl`: `CutElastic` (default; two-entry ring, data never moved), `CutSkid` (output register, `data_o` straight from a flop), `CutBypass` (wires). |
| `chl_fifo` | Valid/ready FIFO of `Depth` items with a `flush_i` and an item count. No combinational path between the handshakes; full throughput from `Depth = 2`; any `Depth`, power of two or not. |
| `chl_find_first` | Position of the first set bit, searching from the LSB or MSB (`Dir`). Log-depth tree; gives leading- and trailing-zero counts too. |

## Use

```toml
[dependencies]
chlotzli = { git = "https://github.com/fischeti/chlotzli.git" }
```

## Development

Needs [astli](https://astli.dev/), Verilator 5 and `just`.

```sh
just lint   # format check, lint, design check
just test   # run every testbench
```

For [slang-server](https://github.com/hudson-trading/slang-server), write its file list once,
and again after adding files:

```sh
just flist
```

Commits run the hooks in `.pre-commit-config.yaml` (formatting, lint, design check, SPDX
headers, typos, and a [conventional commit](https://www.conventionalcommits.org/) message).
Install them once with [prek](https://github.com/j178/prek) or pre-commit:

```sh
prek install
```

## License

Licensed under the [Solderpad Hardware License v2.1](https://solderpad.org/licenses/SHL-2.1/), a
wraparound of the Apache License 2.0; you may instead use it under Apache-2.0. See
[LICENSE](LICENSE).
