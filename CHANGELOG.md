# Changelog

## [0.1.1](https://github.com/fischeti/chlotzli/compare/v0.1.0...v0.1.1) (2026-12-09)


### Miscellaneous Chores

* release 0.1.1 ([b0cdaab](https://github.com/fischeti/chlotzli/commit/b0cdaab8211905d8bb840572506877837224cb16))

## 0.1.0 (2026-11-29)


### ⚠ BREAKING CHANGES

* replace chl_delay with chl_credit_delay, which pipelines the credit return too
* make the multi-item ports of chl_stream_arbiter, chl_stream_mux and chl_stream_xbar packed
* make the wide side of chl_stream_upsize and chl_stream_downsize packed
* require data_t on chl_cut

### Features

* add a clock and reset generator to vip ([c5124da](https://github.com/fischeti/chlotzli/commit/c5124da0d2f89ca9ac4c88d33ed76d9644f2bbcb))
* add a formal proof for chl_credit_tx ([dbd16e4](https://github.com/fischeti/chlotzli/commit/dbd16e4f30dadc4bf2bc2dd819e68edfb4d40696))
* add a formal proof for chl_rob ([7da392a](https://github.com/fischeti/chlotzli/commit/7da392a3c601075e6e75a5cf296cc949e8f8b442))
* add a formal proof for chl_stream_arbiter ([f152513](https://github.com/fischeti/chlotzli/commit/f152513cee77f63ca5ff8ae2168324b6eaef723c))
* add a formal proof for the whole credit link ([5e41cf5](https://github.com/fischeti/chlotzli/commit/5e41cf57978d00c919f1460319cd6c8dd76e4251))
* add a ResetValue to chl_counter, also used by clear_i ([cd7db2d](https://github.com/fischeti/chlotzli/commit/cd7db2defa4836d8ce5ef9e3a58e8bf7d7e3b0aa))
* add a stream scoreboard to vip ([beaa790](https://github.com/fischeti/chlotzli/commit/beaa790dea04afeea5692c97a6424c8824ae7bb7))
* add a yosys synthesis check for every cell ([f68781d](https://github.com/fischeti/chlotzli/commit/f68781dbf6ed266e6c11c0fce36415c72bca9816))
* add chl_addr_decode, an address decoder ([74c139f](https://github.com/fischeti/chlotzli/commit/74c139f44683013ef4458271e3b88413531a8c7d))
* add chl_arbiter, chl_arbiter_weighted and chl_stream_arbiter ([b3b0de9](https://github.com/fischeti/chlotzli/commit/b3b0de90a95f8eacc8d852b560a7cc834adcc035))
* add CHL_ASSUME_RESET_FIRST for the formal harnesses ([98aee71](https://github.com/fischeti/chlotzli/commit/98aee7126c8c75c1d0731b06031eaee06a2fd6e1))
* add chl_cdc_handshake ([cc29b85](https://github.com/fischeti/chlotzli/commit/cc29b852c65fc5ca6d325ae9c93e3aaecac42136))
* add chl_counter ([f1a7f5d](https://github.com/fischeti/chlotzli/commit/f1a7f5db5d34aae6df7d2c5bf3d373bee64791d3))
* add chl_credit_counter, and build chl_credit_tx on it ([e370a1e](https://github.com/fischeti/chlotzli/commit/e370a1e4b3b10f72f271d868e00369811439b2a7))
* add chl_credit_tx, chl_credit_rx and chl_delay ([2128cc9](https://github.com/fischeti/chlotzli/commit/2128cc9a70a8567917aa375ca053b3cbdba571d2))
* add chl_ecc_enc and chl_ecc_dec, a Hsiao SECDED code ([4a4a832](https://github.com/fischeti/chlotzli/commit/4a4a8328f1300b0e81ba8edfc37aa00d76333fbb))
* add chl_fifo ([ef78ae6](https://github.com/fischeti/chlotzli/commit/ef78ae6d59055d674b0b42b37390f4a2bd6df0bd))
* add chl_find_first ([0531992](https://github.com/fischeti/chlotzli/commit/053199293476891c3e9af507146b62fd7eeed0af))
* add chl_lfsr, with maximal-length taps in chl_pkg ([01ac1d6](https://github.com/fischeti/chlotzli/commit/01ac1d6e3380736762433ee3d8533984dfb2ed98))
* add chl_onehot_to_bin ([bb3d7b6](https://github.com/fischeti/chlotzli/commit/bb3d7b6f63b36c758701858e40c691cbefa73555))
* add chl_popcount ([3d7e7a5](https://github.com/fischeti/chlotzli/commit/3d7e7a585a023c6e2baeeba83bef76f07b137a02))
* add chl_rob, a reorder buffer ([d5769ac](https://github.com/fischeti/chlotzli/commit/d5769acc51b663fb59f5740e2dcaa9e48584eb53))
* add chl_rst_sync ([7703b5e](https://github.com/fischeti/chlotzli/commit/7703b5e5c2d2562f359dd562330d4c7f22f2d945))
* add chl_sram_1rw and chl_sram_1r1w, SRAMs with ECC and a read latency of choice ([51d80ba](https://github.com/fischeti/chlotzli/commit/51d80bae6d21bd76023f9e1d0afb409c7fbed231))
* add CHL_STATIC_ASSERT for parameter checks ([4686b7e](https://github.com/fischeti/chlotzli/commit/4686b7eb828ad6d1908802a73f75f4eceddb84bd))
* add chl_stream_fork ([926a648](https://github.com/fischeti/chlotzli/commit/926a648c09f3b2a8e5d73d7adcf03daea5e2228c))
* add chl_stream_join and chl_stream_demux ([be9c93c](https://github.com/fischeti/chlotzli/commit/be9c93c8f76560d6114ebaa2283d02fde4770945))
* add chl_stream_mux ([2555c66](https://github.com/fischeti/chlotzli/commit/2555c66a160df7a38ea3bfdd1714d4b8daaf0fbd))
* add chl_stream_upsize and chl_stream_downsize ([dd053bd](https://github.com/fischeti/chlotzli/commit/dd053bdc53fb621426307250e5a23e1b4b50333e))
* add chl_stream_xbar ([97cbb81](https://github.com/fischeti/chlotzli/commit/97cbb81fd7bb88fd4553fbf4f8e16223b208d856))
* add chl_sync and chl_cdc_fifo ([364079d](https://github.com/fischeti/chlotzli/commit/364079dc7e9a8f157e0520dcbd70022f246b52aa))
* add chl_tech_sram_1rw and chl_tech_sram_1r1w ([23b3371](https://github.com/fischeti/chlotzli/commit/23b3371da28850305b3187c43081062a680cfaaf))
* add formal proofs for chl_ecc and chl_fifo ([75d4fc8](https://github.com/fischeti/chlotzli/commit/75d4fc8c721a1e6c833de3bc986510c255fc3c04))
* add run-time stream checks, bound in behind a checks feature ([4508dea](https://github.com/fischeti/chlotzli/commit/4508deaa8499ec32b7feb9d6aa6eaedfeb5f5bf4))
* add stream source and sink testbench pieces as a vip feature ([67aa953](https://github.com/fischeti/chlotzli/commit/67aa953e8e1339bb7954edd9130f55282f37b0b0))
* add technology clock cells in tech/, replaceable through astli overrides ([56bf694](https://github.com/fischeti/chlotzli/commit/56bf694651b4546a17e7a4ec5d71f4a89e6f52f4))
* carry a technology's SRAM settings and status through chl_tech_pkg ([bd6ba66](https://github.com/fischeti/chlotzli/commit/bd6ba66542a4ea6e501b724bc6918b7e305a5ee2))
* let chl_find_first search for zeros ([e323c9f](https://github.com/fischeti/chlotzli/commit/e323c9f4ebe8b287de55d7be022c35a2502bf7a6))
* replace chl_spill_reg with chl_cut, elastic by default ([6f97323](https://github.com/fischeti/chlotzli/commit/6f97323e25bd4cacf20b21b03a7861c7516c7ca9))
* scaffold chlotzli with chl_spill_reg ([09ba33e](https://github.com/fischeti/chlotzli/commit/09ba33e4af4f8dcd0448c127c95eaa8ae6ee9425))
* select synchronous resets with CHL_SYNC_RESET ([daf8f28](https://github.com/fischeti/chlotzli/commit/daf8f28a51394cdfe9f45d616f93825b0eb1f0df))


### Bug Fixes

* drop +verilator+quiet, unknown to Verilator 5.020 in CI ([9abf45b](https://github.com/fischeti/chlotzli/commit/9abf45be9aeb29024f5f80f6d2e4ea49e3a28c3f))
* keep the checks out of synth and formal ([64daae6](https://github.com/fischeti/chlotzli/commit/64daae6a116dd334b300cc90883b89f857c53718))
* pass the restriction rules of astli 0.6.1 ([9e17ade](https://github.com/fischeti/chlotzli/commit/9e17adef3def02aebc4069f3161bbc7df61bb42c))


### Performance Improvements

* track elastic cut fullness with one bit instead of a count ([95cc281](https://github.com/fischeti/chlotzli/commit/95cc281dbb00ee160950c62b34dcdfa5e8815a3c))
* work out chl_onehot_to_bin's masks at elaboration, not in every evaluation ([3b45bd0](https://github.com/fischeti/chlotzli/commit/3b45bd028d3ded5d41597c9b95cdf7f53eeaf585))


### Code Refactoring

* make the multi-item ports of chl_stream_arbiter, chl_stream_mux and chl_stream_xbar packed ([df7add3](https://github.com/fischeti/chlotzli/commit/df7add312aeb7771e68a5937d0f7d4e93a295bc3))
* make the wide side of chl_stream_upsize and chl_stream_downsize packed ([17c41ed](https://github.com/fischeti/chlotzli/commit/17c41ed0c0991b11d1f52976a59e1a9148d04c77))
* replace chl_delay with chl_credit_delay, which pipelines the credit return too ([e195890](https://github.com/fischeti/chlotzli/commit/e195890adb017b79efe1a33182f2199ed3ce875e))
* require data_t on chl_cut ([ecd87c3](https://github.com/fischeti/chlotzli/commit/ecd87c30c513e40abd6a7f3a764bc3143edadd1c))
