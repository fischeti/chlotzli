# Testbenches run by `just test`.
tbs := "tb_chl_arbiter tb_chl_arbiter_weighted tb_chl_cdc_fifo tb_chl_cdc_handshake tb_chl_cut tb_chl_fifo tb_chl_find_first tb_chl_rst_sync tb_chl_stream_arbiter tb_chl_stream_arbiter_equiv tb_chl_stream_demux tb_chl_stream_fork tb_chl_stream_join tb_chl_sync"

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

# Write the file list for slang-server: every source, so cells no testbench reaches resolve too.
flist:
    astli files -q > .slang/chlotzli.f

# Remove build output.
clean:
    astli clean
