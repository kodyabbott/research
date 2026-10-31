# llama.cpp on the M5 Max: the Qwen models already on disk

<!-- AI-ASSISTED-NOTE -->
> [!NOTE]
> This is an AI-assisted research report. Research was conducted collaboratively using Claude Code (Anthropic, Claude Opus 5.5). For more information, see the [main research repository](https://github.com/kodyabbott/research).
<!-- /AI-ASSISTED-NOTE -->

Measured October 31, 2026, on this MacBook Pro: Apple M5 Max, 128 GB unified memory, macOS 27.2 (26B123), AC power. Homebrew llama.cpp 0.7.0 (build 11669, commit 620d2225c), Metal backend. Kody asked whether the models already downloaded here run in llama.cpp, and to benchmark his three Qwen models. I took those to be the three in the newest Ollama store (`model-cache/pi-ollama`).

**Result.** Yes. All three Qwen models run with no conversion. Qwen3-Coder and Qwen3.8-27B load straight from their Ollama blob files. Flash-Next is a 3-shard split. I ran the Hugging Face download copy, which keeps the `-0000N-of-00003` shard filenames; I did not test loading the shards under their Ollama blob names. Its shards are byte-identical to the Ollama blobs. Qwen3-Coder 30B generates at 154 tok/s, Qwen3.8-Flash-Next at 49 tok/s, and Qwen3.8-27B at 19 tok/s. For the two Qwen3.8 models, llama.cpp's generation speed matches the earlier Ollama 0.34.4 runs to within 2%. Qwen3-Coder ran 13% faster than the Sep 22 Ollama 0.32.13 figure, but the two numbers are timed differently (see caveats).

## The three Qwen models

`llama-bench -ngl 99 -fa 1 -p 512,4096 -n 128 -r 5`: mean ± standard deviation over 5 repetitions. llama-bench runs a warmup pass by default (`--no-warmup` skips it), yet the first timed repetition still sometimes differs from the rest; for every row here except GPT-OSS-120B, mean and median are within 3%. pp = prompt processing (prefill) at 512 and 4096 tokens; tg128 = generation of 128 tokens from an empty context.

| Model (Ollama name) | Arch (llama.cpp) / quant (artifact name) | Tensor GB | Params | pp512 tok/s | pp4096 tok/s | tg128 tok/s |
|---|---|---:|---:|---:|---:|---:|
| `qwen3-coder:30b` | qwen3moe 30B.A3B, Q4_K_M | 18.6 | 30.5B | 3591 ± 18 | 2914 ± 5 | **154.4 ± 0.1** |
| `qwen3.8-flash-next-ud-q3kxl` | qwen4exp A3B, UD-Q3_K_XL | 90.0 | 176.9B | 960 ± 53 | 913 ± 44 | **49.2 ± 0.1** |
| `qwen3.8:27b-q8_0` | qwen35 27B dense, Q8_0 | 29.0 | 27.3B | 814 ± 8 | 700 ± 8 | **19.0 ± 0.1** |

Arch strings and parameter counts are what llama-bench reports from the GGUF ([raw runs](runs/)). Quant labels are the artifact names; llama-bench itself reports `Q3_K - Medium` for Flash-Next and `BF16` for GPT-OSS-120B. Both MoE models use only a small slice of their parameters per token, which is why they generate far faster than the dense 27B even though they are larger on disk. Qwen3-Coder activates about 3B. llama.cpp labels Flash-Next `A3B`, but its model card says "125B with 6B activated" (quoted in [stock-qwen notes.md:42](../stock-qwen-m5-benchmark/notes.md#L42)). Flash-Next is 90 GB, under Metal's reported recommended working set (`recommendedMaxWorkingSetSize = 115448.73 MB` in [its log](runs/qwen3.8-flash-next-ud-q3kxl.log)). All runs requested every layer on the GPU (`-ngl 99`), but the logs record only the Metal startup lines, not buffer placement. I cannot confirm that no Flash-Next weights fell back to CPU memory.

### Against the earlier Ollama runs of the same files

| Model | llama.cpp tg128, median of 5 | Ollama gen tok/s, median of 3 | Ollama source |
|---|---:|---:|---|
| Qwen3-Coder 30B | 154.4 | 136.32 (0.32.13) | [mac-model-benchmarks/README.md:30](../mac-model-benchmarks/README.md#L30) |
| Qwen3.8-Flash-Next | 49.2 | 50.05 (0.34.4, thinking off) | [stock-qwen-m5-benchmark/README.md:35](../stock-qwen-m5-benchmark/README.md#L35) |
| Qwen3.8-27B | 18.9 | 18.83 (0.34.4, thinking off) | [stock-qwen-m5-benchmark/README.md:33](../stock-qwen-m5-benchmark/README.md#L33) |

The model bytes are identical. The Sep 22 Qwen3-Coder run's recorded Modelfile points at blob `1194192c…` ([run record, line 1503](../mac-model-benchmarks/runs/20260922-qwen.json#L1503)). The stock-qwen notes record blob `2bb22714…` for the 27B and Flash-Next shards `f2ef4328…`, `7d230e7c…`, `21d4f90f…` ([notes.md:14](../stock-qwen-m5-benchmark/notes.md#L14), [:40](../stock-qwen-m5-benchmark/notes.md#L40)). Those are the same files llama.cpp read here.

The measurements are not identical: Ollama's numbers are `eval_count / eval_duration` on a ~100-word chat response with the chat template applied, while llama-bench times 128 raw tokens with no template. Prefill is not compared because the Ollama ingest test used a ~7,000-token prompt and llama-bench used 512 and 4096 tokens.

The takeaway: on generation speed, llama.cpp is not meaningfully faster than Ollama for the Qwen3.8 models on this Mac. Prefill was not compared. The Qwen3-Coder gap is suggestive at most, given the different Ollama version (0.32.13), timing boundary, and OS: the Ollama runs were on macOS 26.5 (Sep 22) and 27.0 (Sep 29-30); these runs are on 27.2.

## Everything else on disk (appendix)

Same command, run in the same pass.

| Model | Arch (llama.cpp) / quant (artifact name) | Tensor GB | pp512 | pp4096 | tg128 |
|---|---|---:|---:|---:|---:|
| Qwen3.6-35B-A3B HauhauCS (uncensored) | qwen35moe 35B.A3B Q4_K_M | 21.2 | 3317 ± 11 | 3118 ± 58 | 130.6 ± 1.2 |
| Qwen3.8-27B Ultra Heretic (llmfan46) | qwen35 27B Q8_0 | 30.5 | 815 ± 4 | 681 ± 36 | 18.2 ± 0.0 |
| Gemma 4 31B-it (unsloth) | gemma4 31B Q8_0 | 32.6 | 696 ± 5 | 560 ± 14 | 16.4 ± 0.0 |
| Gemma 4 31B Heretic (llmfan46) | gemma4 31B Q8_0 | 32.6 | 693 ± 6 | 547 ± 24 | 16.3 ± 0.0 |
| Qwen3-Coder-Next abliterated (huihui-ai, quantized by bartowski) | qwen3next 80B.A3B Q4_K_M | 48.6 | 2077 ± 12 | 2020 ± 50 | 97.3 ± 0.1 |
| GPT-OSS-120B HauhauCS | gpt-oss 120B, MXFP4 (reported as BF16) | 65.4 | 1562 ± 245 (median 1441) | 1457 ± 37 | 76.1 ± 2.9 (median 74.6) |

llama-bench labels the GPT-OSS file `BF16`, but that is only the GGUF's file-type field. The loader's per-tensor count (`llama-bench -v`) is 108 `mxfp4`, 146 `bf16`, and 433 `f32` tensors, so the expert weights are MXFP4, matching the Ollama tag `hf.co/HauhauCS/GPTOSS-120B-Uncensored-HauhauCS-Aggressive/MXFP4`.

## What does not work

- **Ollama's `gpt-oss:20b`** fails with `unknown model architecture: 'gptoss'` ([log](runs/loadtest-ollama-gpt-oss-20b.log), line 60). Its GGUF header says `general.architecture = gptoss`; the HauhauCS 120B GGUF says `gpt-oss` and loads. So llama.cpp supports gpt-oss, but Ollama's own registry conversion uses a non-upstream architecture string. The upstream `ggml-org/gpt-oss-20b-GGUF` should work, but I did not download or test it.
- **MLX safetensors** (DeepSeek-V4-Flash, Qwen3-Coder 4-bit MLX, gpt-oss-20b MXFP4-Q8) are a different format and were not tried.
- **`~/.cache/huggingface/hub`** holds 14 model entries, but they are metadata only (8-80 KB each), with no weights.

## Caveats

- Throughput only. No quality, coding, or chat-template tests were run, and llama-bench does not apply chat templates or thinking modes.
- Generation is measured from an empty context; speed at long context depth (`-d`) was not tested.
- This was an interactive desktop session, not an isolated host. One pass, run once. I checked that `ollama ps` showed no loaded model before the pass, but did not save that output, and recorded no thermal or fan state.
- The `nightly-bench-d5808e5874e660a8` Ollama blob (`bd0110e9…`) is Ollama's import of the Gemma download benchmarked above. Their hashes differ, but all 15,911 differing bytes sit at offsets 15,765,043-15,784,340, before tensor data starts at 15,834,176. So the weights are identical and only the metadata section changed. A third byte-identical copy of the download also sits in that store as blob `d5808e58…`. Only the verified original was run.

## Reproduce

```bash
brew install llama.cpp   # these runs: 0.7.0, build 11669 (620d2225c); newer builds may differ
./run_all.sh          # paths in models.tsv, relative to ~/Documents/Codex/model-cache
python3 summarize.py  # prints one raw table and writes summary.json; the README tables were hand-formatted from it
```

[notes.md](notes.md) has the inventory, dedupe hashes, and method log.
