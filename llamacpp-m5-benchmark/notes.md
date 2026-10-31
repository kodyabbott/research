# Notes -- llama.cpp on the M5 Max

Question (Kody, 2026-10-31): can the models already downloaded on this Mac run in llama.cpp, and how fast?

## Environment

- MacBook Pro M5 Max, 128 GB (`sysctl hw.memsize` = 137438953472), macOS 27.2 (26B123), AC power, battery 100%.
- `iogpu.wired_limit_mb: 0` (default Metal wired-memory limit, not raised).
- llama.cpp from Homebrew: `llama.cpp 0.7.0`, `llama-bench --version` = build 11669, commit 620d2225c, AppleClang 21.0.0.
- Ollama.app server running but idle (`ollama ps` empty) during runs; its default store `~/.ollama/models` is empty.

## Inventory -- what is on disk

- `~/.cache/huggingface/hub`: 14 `models--*` entries, all 8-80 KB. README/metadata only, no weights. Not usable.
- `~/.ollama/models/blobs`: empty.
- Weights actually live under `~/Documents/Codex/model-cache/`, in per-project Ollama stores (`*/ollama/blobs`), one HF download dir, and MLX safetensors.
- Ollama model blobs are plain GGUF files (all start with magic `GGUF`), named by SHA-256, so llama.cpp can load them directly by path. Manifests in `*/ollama/manifests` map names to digests.
- MLX safetensors (DeepSeek-V4-Flash 2.4-bit, Qwen3-Coder-30B 4-bit, gpt-oss-20b MXFP4-Q8) are not llama.cpp candidates without conversion. Out of scope.

### Dedupe

- `1194192c` (qwen3-coder:30b), `2bb22714` (qwen3.8:27b-q8_0), `0ed271ff` (GPT-OSS-120B HauhauCS, two manifest names) each appear in two stores/manifests -- run once.
- Qwen3.8-Flash-Next UD-Q3_K_XL: I hashed HF shard 2 (`7d230e7c...` = the Ollama blob); the adversarial reviewer hashed all three, and they match `f2ef4328...`, `7d230e7c...`, `21d4f90f...`, the same digests the Ollama manifest and `../stock-qwen-m5-benchmark/notes.md:40` list. Same bytes. Used the HF copy because llama.cpp needs the `-0000N-of-00003` split filenames to find the other shards.
- `nightly-bench-d5808e5874e660a8` Ollama blob (`bd0110e9...`) is Ollama's import of `mac-benchmarks/downloads/gemma-4-31B-it-Q8_0.gguf` (SHA-256 `d5808e58...`, unsloth, see `../mac-model-benchmarks/gemma-import.json`). Same byte size (32,635,677,632) but different hash, both report `general.name = Gemma-4-31B-It`, Q8_0. Benchmarked the verified original download only. Resolved: `cmp -l` gives 15,911 differing bytes at offsets 15,765,043-15,784,340; parsing the GGUF header puts tensor data at 15,834,176 (alignment 32). All differences are in the KV metadata; the reviewer reports two reordered keys. Weights are identical. The store also holds blob `sha256-d5808e58…`, a byte-identical copy of the download.

### Load test (`llama-bench -p 32 -n 8 -r 1`)

10 unique GGUFs tried, 9 load (Gemma blob/download counted once):

- FAIL `gpt-oss:20b` (Ollama library, blob `e7b273f9`): `unknown model architecture: 'gptoss'`. The original load-test output was not saved; re-ran after review and saved it as `runs/loadtest-ollama-gpt-oss-20b.log` (line 60, exit 1).
  - Read `general.architecture` from the GGUF header: Ollama's library blob says `gptoss`; the HauhauCS 120B GGUF from HF says `gpt-oss` and loads fine. So llama.cpp supports gpt-oss; Ollama's own registry conversion uses a non-upstream arch string.
  - Optional follow-up (not done -- no downloads): `ggml-org/gpt-oss-20b-GGUF` is the upstream conversion.
- OK: everything else, see `models.tsv`.

## Method

`run_all.sh`: one `llama-bench` process per model, smallest to largest, `-ngl 99 -fa 1 -p 512,4096 -n 128 -r 5 -o json`. Raw JSON + stderr per model in `runs/`.

- pp512 / pp4096 = prompt processing (prefill) tok/s; tg128 = generation tok/s, from an empty context.
- Pure kernel throughput, no chat template, no HTTP. Not comparable 1:1 with the application-path latencies in `../mac-model-benchmarks`.
- Interactive desktop session, not an isolated host.

## Log
- 2026-10-31 03:40-03:49: full pass, all 9 models exit 0 (`runs/progress.log`). Full pass took 8 min 18 s (03:40:42 to 03:49:00).
- Kody said mid-run there should be 3 Qwen versions and those are the target. I took that to mean the three Qwen models in `pi-ollama` (the store dedicated to these three; mac-benchmarks also has three manifests, but only one is Qwen (gpt-oss:20b, Gemma import, qwen3-coder:30b); pi-ollama is the only store whose three manifests are all Qwen; pi-ollama manifests are dated Oct 26, the folder Oct 30) -- my inference, not confirmed by Kody (qwen3-coder:30b, qwen3.8:27b-q8_0, qwen3.8-flash-next-ud-q3kxl). All three were in the pass; the README leads with them, the rest go in the appendix.
- Ollama comparison: same blobs. Gen tok/s from `../stock-qwen-m5-benchmark/README.md:33,35` (0.34.4, thinking off) and `../mac-model-benchmarks/README.md:30` (0.32.13). Different timing boundary, so this is indicative only.
- llama-bench reports the GPT-OSS-120B file type as BF16, but the Ollama tag says MXFP4. `llama-bench -v` tensor counts: 108 mxfp4, 146 bf16, 433 f32 -- experts are MXFP4; BF16 is just the file-type field.
- Removed the "A5.1B" active-param label I had put in models.tsv from memory -- unsourced.
- README banner: Kody confirmed the session model is Claude Opus 5.5 (medium effort); banner updated.
- Verified Ollama runs used the same bytes: mac-model-benchmarks/runs/20260922-qwen.json:1503 (Modelfile FROM blob 1194192c); stock-qwen-m5-benchmark/notes.md:14,40 (2bb22714; Flash-Next shards f2ef4328/7d230e7c/21d4f90f). Fixed README headline: Flash-Next ran from the HF split copy, not the Ollama blobs.
