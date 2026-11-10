# chlotzli

*Chlötzli* (Swiss German): little building blocks.

A library of small, reusable SystemVerilog RTL cells.

## Conventions

- Modules are named `chl_<name>`, e.g. `chl_spill_reg`.
- Shared types and functions live in `chlotzli_pkg`.
- Flip-flop macros are `` `CHL_* `` in `include/chlotzli/registers.svh`.
- Clocks are `clk_i`, active-low asynchronous resets are `rst_ni`.

## Cells

| Cell | Description |
|---|---|
| `chl_spill_reg` | Cuts all combinational paths of a valid/ready handshake at full throughput. |

## Use

```toml
[dependencies]
chlotzli = { git = "<url>" }
```

## Development

Needs [astli](https://astli.dev/), Verilator 5 and `just`.

```sh
just lint   # format check, lint, design check
just test   # run every testbench
```
