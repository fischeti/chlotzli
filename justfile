# Copyright 2026 Tim Fischer
# SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1

# yosys for `just synth`; it needs `read_slang`. Set `CHL_YOSYS` to one that has it, such as
# OSS CAD Suite's `bin/yosys`, or to `yosys -m slang` for a yosys with the yosys-slang plugin.
yosys := env("CHL_YOSYS", "yosys")
# sby for `just formal`, such as OSS CAD Suite's `bin/sby`, which runs the suite's yosys.
sby := env("CHL_SBY", "sby")
# Reset style of the cells: `async` (the default) or `sync`, which defines `CHL_SYNC_RESET`. Every
# recipe below that builds the cells takes it, as in `just reset=sync test`, or from `CHL_RESET`.
reset := env("CHL_RESET", "async")
# The simulation checks, for the recipes that build with them: `lint` and `test`.
checks := "--features checks"
defines := if reset == "sync" { "-D CHL_SYNC_RESET" } else if reset == "async" { "" } else { error("reset must be `async` or `sync`, not `" + reset + "`") }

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
    astli lint {{defines}} {{checks}} --tests $tops
    astli check {{defines}} {{checks}} --tests $tops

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
        exec astli test {{defines}} {{checks}} "${args[@]:0:$i}" -- +verilator+quiet "${args[@]:$((i + 1))}"
      fi
    done
    exec astli test {{defines}} {{checks}} "$@" -- +verilator+quiet

# Synthesize every top in `syn/` without the checks, with `syn/synth.ys`: it fails on latches,
# logic loops and multiply driven nets. Logs go to `.astli/synth/`.
synth:
    #!/usr/bin/env bash
    set -uo pipefail
    out=.astli/synth
    mkdir -p "$out"
    rc=0
    for top in $(just _syn-tops); do
      astli files -q --no-features {{defines}} --top "$top" > "$out/$top.f" &&
        {{yosys}} -q -l "$out/$top.log" -p "read_slang -f $out/$top.f --top $top; script syn/synth.ys" > /dev/null
      if [ $? -eq 0 ]; then echo "ok    $top"; else echo "FAIL  $top (see $out/$top.log)"; rc=1; fi
    done
    if [ "$rc" -eq 0 ]; then echo "=== synthesis: PASS ==="; else echo "=== synthesis: FAIL ==="; fi
    exit $rc

# Prove the harnesses in `formal/`: every task of `formal/chlotzli.sby`, or those whose names
# contain a filter, as in `just formal fifo`. Each harness's file list leaves the checks out. Work
# directories, with a trace for every failure, go to `.astli/formal/`.
formal filter="":
    #!/usr/bin/env bash
    set -uo pipefail
    out=.astli/formal
    mkdir -p "$out"
    read -r sby _ <<< "{{sby}}"
    if ! command -v "$sby" > /dev/null; then
      echo "error: no sby at '$sby'; set CHL_SBY, such as to OSS CAD Suite's bin/sby" >&2
      exit 1
    fi
    # Every harness, `formal/fv_<name>.sv`, is a top.
    tops=$(for f in formal/fv_*.sv; do basename "$f" .sv; done | sed 's/^/--top /')
    astli files -q --no-features {{defines}} $tops > "$out/formal.f" || exit 1
    tasks=$(sed -n '/^\[tasks\]/,/^\[/{/^[a-z]/s/ .*//p;}' formal/chlotzli.sby | grep -F -- "{{filter}}")
    if [ -z "$tasks" ]; then echo "no task matches '{{filter}}'"; exit 1; fi
    for task in $tasks; do rm -rf "$out/chlotzli_$task"; done
    {{sby}} -f --prefix "$out/chlotzli" formal/chlotzli.sby $tasks > "$out/sby.log" 2>&1
    rc=0
    for task in $tasks; do
      dir="$out/chlotzli_$task"
      if [ ! -f "$dir/status" ]; then echo "ERROR  $task (not run, see $out/sby.log)"; rc=1; continue; fi
      status=$(cut -d' ' -f1 "$dir/status")
      if [ "$status" = PASS ]; then echo "ok    $task"; else echo "$status  $task (see $dir/logfile.txt)"; rc=1; fi
    done
    if [ "$rc" -eq 0 ]; then echo "=== formal: PASS ==="; else echo "=== formal: FAIL ==="; fi
    exit $rc

# The tops in `syn/`: the modules there that nothing instantiates.
_syn-tops:
    @astli files -q --emit tops syn/*.sv

# Remove build output.
clean:
    astli clean
