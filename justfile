# yosys for `just synth`; it needs `read_slang`. Set `CHL_YOSYS` to one that has it, such as
# OSS CAD Suite's `bin/yosys`, or to `yosys -m slang` for a yosys with the yosys-slang plugin.
yosys := env("CHL_YOSYS", "yosys")

# List available recipes.
default:
    @just --list

# Format all sources.
fmt:
    astli fmt

# Check formatting, lint and design: every file, every test's points and every top in `syn/`, which
# `astli lint` and `astli check` elaborate only when named.
lint:
    #!/usr/bin/env bash
    set -euo pipefail
    tops=$(just _syn-tops | sed 's/^/--top /')
    astli fmt --check
    astli lint --tests $tops
    astli check --tests $tops

# Build and run every test, or those a filter selects: `just test fifo`. Arguments go to
# `astli test`, and those after `--` to every run, as in
# `just test --exact 'tb_chl_fifo[Depth=8]' --nocapture -- +foo`.
[positional-arguments]
test *args:
    #!/usr/bin/env bash
    set -eo pipefail
    args=("$@")
    for i in "${!args[@]}"; do
      if [ "${args[$i]}" = -- ]; then
        exec astli test "${args[@]:0:$i}" -- +verilator+quiet "${args[@]:$((i + 1))}"
      fi
    done
    exec astli test "$@" -- +verilator+quiet

# Synthesize every top in `syn/` without the checks, with `syn/synth.ys`: it fails on latches,
# logic loops and multiply driven nets. Logs go to `.astli/synth/`.
synth:
    #!/usr/bin/env bash
    set -uo pipefail
    out=.astli/synth
    mkdir -p "$out"
    rc=0
    for top in $(just _syn-tops); do
      astli files -q --no-features --top "$top" > "$out/$top.f" &&
        {{yosys}} -q -l "$out/$top.log" -p "read_slang -f $out/$top.f --top $top; script syn/synth.ys" > /dev/null
      if [ $? -eq 0 ]; then echo "ok    $top"; else echo "FAIL  $top (see $out/$top.log)"; rc=1; fi
    done
    if [ "$rc" -eq 0 ]; then echo "=== synthesis: PASS ==="; else echo "=== synthesis: FAIL ==="; fi
    exit $rc

# Write the file list for slang-server: every source, so cells no testbench reaches resolve too.
flist:
    astli files -q > .slang/chlotzli.f

# The tops in `syn/`: the modules there that nothing instantiates.
_syn-tops:
    @astli files -q --emit tops syn/*.sv

# Remove build output.
clean:
    astli clean
