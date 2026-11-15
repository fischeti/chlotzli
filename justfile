# Testbenches run by `just test`.
tbs := "tb_chl_arbiter tb_chl_arbiter_weighted tb_chl_cdc_fifo tb_chl_cdc_handshake tb_chl_counter tb_chl_credit tb_chl_credit_counter tb_chl_credit_delay tb_chl_cut tb_chl_ecc tb_chl_fifo tb_chl_find_first tb_chl_lfsr tb_chl_onehot_to_bin tb_chl_popcount tb_chl_rst_sync tb_chl_stream_arbiter tb_chl_stream_arbiter_equiv tb_chl_stream_demux tb_chl_stream_downsize tb_chl_stream_fork tb_chl_stream_join tb_chl_stream_mux tb_chl_stream_upsize tb_chl_stream_xbar tb_chl_sync"

# Tops synthesized by `just synth`, from `syn/`.
syn_tops := "syn_chl_arbiter_fixed syn_chl_arbiter_rr syn_chl_arbiter_weighted syn_chl_cdc_fifo syn_chl_cdc_handshake syn_chl_counter syn_chl_credit_counter syn_chl_credit_delay syn_chl_credit_rx syn_chl_credit_tx syn_chl_cut_bypass syn_chl_cut_elastic syn_chl_cut_skid syn_chl_ecc_dec syn_chl_ecc_enc syn_chl_fifo syn_chl_find_first syn_chl_lfsr syn_chl_onehot_to_bin syn_chl_popcount syn_chl_rst_sync syn_chl_stream_arbiter_mux syn_chl_stream_arbiter_tree syn_chl_stream_demux syn_chl_stream_downsize syn_chl_stream_fork syn_chl_stream_join syn_chl_stream_mux syn_chl_stream_upsize syn_chl_stream_xbar syn_chl_sync"

# yosys for `just synth`; it needs `read_slang`. Set `CHL_YOSYS` to one that has it, such as
# OSS CAD Suite's `bin/yosys`, or to `yosys -m slang` for a yosys with the yosys-slang plugin.
yosys := env("CHL_YOSYS", "yosys")

# `--top` for every testbench and synthesis top.
tops := "--top " + replace(tbs + " " + syn_tops, " ", " --top ")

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

# Synthesize every top in `syn/` without the checks, with `syn/synth.ys`: it fails on latches,
# logic loops and multiply driven nets. Logs go to `.astli/synth/`.
synth:
    #!/usr/bin/env bash
    set -uo pipefail
    out=.astli/synth
    mkdir -p "$out"
    rc=0
    for top in {{syn_tops}}; do
      astli files -q --no-features --top "$top" > "$out/$top.f" &&
        {{yosys}} -q -l "$out/$top.log" -p "read_slang -f $out/$top.f --top $top; script syn/synth.ys" > /dev/null
      if [ $? -eq 0 ]; then echo "ok    $top"; else echo "FAIL  $top (see $out/$top.log)"; rc=1; fi
    done
    if [ "$rc" -eq 0 ]; then echo "=== synthesis: PASS ==="; else echo "=== synthesis: FAIL ==="; fi
    exit $rc

# Write the file list for slang-server: every source, so cells no testbench reaches resolve too.
flist:
    astli files -q > .slang/chlotzli.f

# Remove build output.
clean:
    astli clean
