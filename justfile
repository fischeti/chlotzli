# Testbenches run by `just test`.
tbs := "tb_chl_spill_reg"

# `--top` for every testbench.
tops := "--top " + replace(tbs, " ", " --top ")

# List available recipes.
default:
    @just --list

# Format all sources.
fmt:
    astli fmt

# Check formatting, lint and design.
lint:
    astli fmt --check
    astli lint {{tops}}
    astli check {{tops}}

# Build and run one testbench.
sim top *args:
    astli run --top {{top}} -- +verilator+quiet {{args}}

# Run all testbenches.
test:
    #!/usr/bin/env bash
    set -uo pipefail
    rc=0
    for tb in {{tbs}}; do
      just sim "$tb" || rc=1
    done
    if [ "$rc" -eq 0 ]; then echo "=== regression: PASS ==="; else echo "=== regression: FAIL ==="; fi
    exit $rc

# Remove build output.
clean:
    astli clean
