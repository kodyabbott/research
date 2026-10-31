# Official Qwen BF16 on the M5 Max: MLX vs llama.cpp on the same weights

<!-- AI-ASSISTED-NOTE -->
> [!NOTE]
> This is an AI-assisted research report. Research was conducted collaboratively using Claude Code (Anthropic, Claude Opus 5.5). For more information, see the [main research repository](https://github.com/kodyabbott/research).
<!-- /AI-ASSISTED-NOTE -->

Measured October 31, 2026, on a MacBook Pro with an Apple M5 Max and 128 GB of unified memory, running macOS 27.2 (26B123) on AC power. This follows up [../llamacpp-m5-benchmark](../llamacpp-m5-benchmark/), which ran Ollama's quantized copies. Kody asked to download the stock models from Qwen directly, run them unquantized in BF16, and compare MLX against llama.cpp.

**Result.** On the same BF16 weights:

- **Generation:** llama.cpp is faster, 5-9% for the 27B and 6% for Coder at 512 context. At 4,096 context, Coder's 3% lead is marginal against the ~2% run-to-run noise I measured.
- **Long prompts:** MLX is faster. At 4,096 prompt tokens it prefills 1.5x faster on Qwen3-Coder, after matching batch sizes, and 1.3-1.4x faster on Qwen3.8-27B. The 27B range spans two identical llama.cpp runs that differed by 8%.
- **Short prompts:** at 512 tokens the two runtimes are within the noise as measured. After an estimated correction for how MLX times prefill, MLX's 27B leads by 13-17%. I can't call Coder.

BF16 generates at about half the speed of the quantized files Ollama ships: Qwen3-Coder 75 vs 154 tok/s, and Qwen3.8-27B 10 vs 19 tok/s.

## Setup

| | Qwen3-Coder-30B-A3B-Instruct | Qwen3.8-27B |
|---|---|---|
| HF repo, revision | `Qwen/Qwen3-Coder-30B-A3B-Instruct` @ `b2cff646…` | `Qwen/Qwen3.8-27B` @ `1d4bf0f2…` |
| Architecture | qwen3_moe, about 3B active | qwen3_5, not MoE: 48 linear-attention + 16 full-attention layers |
| BF16 GGUF file size | 61.1 GB | 54.7 GB |
| MLX peak memory | 62.3-62.7 GB | 54.9-57.2 GB |

- **Downloads:** every LFS file was checked against the SHA-256 that Hugging Face publishes for the pinned revision, with 0 mismatches. Full revisions are in [notes.md](notes.md#downloads).
- **MLX:** mlx 0.32.4 and mlx-lm 0.32.2 load the safetensors directly ([requirements-mlx.txt](requirements-mlx.txt)). MLX's peak memory is roughly the BF16 size, which confirms it did not quantize on load.
- **llama.cpp:** Homebrew 0.8.0, build 11960, commit 8642541b2 ([version.txt](runs/llamacpp-0.8.0/version.txt)). It reads the GGUF that `convert_hf_to_gguf.py --outtype bf16` produced from the v0.8.0 source tag. For Coder, the converter copies the BF16 matrices unchanged and upcasts the norms and the MoE router (`ffn_gate_inp`) to F32. The upcast is exact. For the 27B, it also transforms some values in `conversion/qwen.py`: it stores `A_log` as `-exp(A_log)` (line 406), adds 1 to the norm weights (line 412), and reorders the V heads of the linear-attention layers, along with the dependent z, a/b, A_log/dt_bias, conv1d and out_proj tensors (the class at lines 463-655). It also stores the conv1d, SSM and norm tensors in F32. The language-model weights are therefore mathematically the same, but not bit-for-bit identical: the GGUF bakes these transforms in, while MLX applies them itself. MLX adds the norm +1 at load time to the BF16 weights (`mlx_lm/models/qwen3_5.py:371`, applied because the raw-checkpoint check at :369 is true for this checkpoint), and it keeps `A_log` in log form for its kernel (`:189`). I did not compare outputs token-for-token ([Coder log](runs/convert-Qwen3-Coder-30B-A3B-Instruct.log), [27B log](runs/convert-Qwen3.8-27B.log)).

## MLX vs llama.cpp, BF16

Every figure is a median of 5 timed trials after a warmup, in tok/s. Commands:

- **MLX:** `mlx_lm.benchmark -p {512,4096} -g 128 -n 5`. Its generation is timed after a prompt of that length, so "gen @ 4096" means generating 128 tokens with 4,096 tokens already in context.
- **llama.cpp:** `llama-bench -ngl 99 -fa 1`. Prefill uses `-p 512,4096 -n 0`, and generation uses `-n 128 -d 0,512,4096` to match MLX's context depths.

| Model | Test | MLX | llama.cpp | Faster |
|---|---|---:|---:|---|
| Qwen3-Coder 30B-A3B | prefill 512 | 2,625 | 2,628 (ub 512) / 2,901 (ub 2048) | ≈ / llama.cpp +11% |
| | prefill 4096 | **5,310** | 2,463 (ub 512) / 3,455 (ub 2048) | MLX 2.2x / 1.5x |
| | gen @ 512 | 70.6 | **74.7** | llama.cpp +6% |
| | gen @ 4096 | 67.0 | **68.7** | llama.cpp +3% |
| Qwen3.8-27B | prefill 512 | 754 | 764 (ub 512) / 732 (ub 2048) | ≈ as measured; MLX 13-17% after adjustment (below) |
| | prefill 4096 | **939** | 658 (ub 512) / 623 (ub 2048) | MLX 1.4x |
| | gen @ 512 | 9.20 | **10.07** | llama.cpp +9% |
| | gen @ 4096 | 9.18 | **9.67** | llama.cpp +5% |

At depth 0, llama.cpp's tg128 is 75.2 for Coder and 10.09 for the 27B. MLX has no depth-0 generation test.

**MLX's prefill figure includes a single-token step.** mlx-lm prefills all but the last prompt token in batched chunks. It then runs the last token as a separate single-token step and samples the first output token (`mlx_lm/generate.py:437-466`). `prompt_tps` divides the prompt length by the time to that first token (`:736-737`). llama-bench's `pp` test has no such step. If I estimate that step's cost as one generation step (1 / gen tok/s), subtract it from the prompt time, and divide the remaining P − 1 batched tokens by what's left, MLX's prefill rates come out as follows:

| Model | Prompt | As measured | Adjusted (estimate) | llama.cpp, ub 2048 |
|---|---:|---:|---:|---:|
| Coder | 512 | 2,625 | 2,825 | 2,901 |
| Coder | 4,096 | 5,310 | 5,413 | 3,455 |
| 27B | 512 | 754 | 896 | 732 |
| 27B | 4,096 | 939 | 963 | 623 |

The adjustment is an estimate, not a measurement. Its effect is largest for the 27B at 512 tokens, where one generation step is about 16% of the measured prefill time. On this adjustment, the 27B's "≈" at 512 is really an MLX lead of about 17% over llama.cpp's default-batch 764, or 13% over the repeat run's 793 (see the A/A pair in the follow-up section). MLX's generation figure has a matching small bias: 128 tokens over 127 timed steps, so it overstates MLX by about 0.8%. That makes the llama.cpp generation leads slightly conservative.

**Batch size matters for prefill.** llama-bench defaults to `n_ubatch = 512`, while `mlx_lm.benchmark` defaults to `--prefill-step-size 2048` (`mlx_lm/benchmark.py:65-67` in the installed package). For Coder, matching MLX's step size (`-b 2048 -ub 2048`) raised llama.cpp's 4,096-token prefill from 2,463 to 3,455 tok/s. MLX still leads, but by 1.5x instead of 2.2x. I did not try `-ub 4096` or other llama.cpp tuning, so 1.5x is the gap at matched step size, not against llama.cpp's best configuration. For the 27B, the larger micro-batch made it 4-5% slower: 764 → 732 at 512 tokens, and 658 → 623 at 4,096. Raw files are `runs/llamacpp-0.8.0/*-pp.json` and `*-pp-ub2048.json`. Coder's 512-token prefill also rose 10% with `-ub 2048` (2,628 → 2,901). A 512-token prompt fits in one micro-batch either way, so I expected no change and have not explained it.

From 512 to 4,096 tokens, MLX's Coder prefill rises 2.0x (2,625 → 5,310). llama.cpp's falls 6% at ub 512 (2,628 → 2,463) and rises 19% at ub 2048 (2,901 → 3,455). I have not profiled why.

## Follow-up: the 27B without its MTP layer, and what it shows about noise

The first 27B GGUF kept Qwen's MTP layer, which mlx-lm drops (see caveats). I reconverted it with `--no-mtp`, which gave 851 tensors instead of 866 and 53.8 GB instead of 54.6 GB, and re-ran the same two llama-bench commands. Figures are medians of 5, in tok/s.

| 27B BF16, llama.cpp | prefill 512 | prefill 4096 | gen @ 0 | gen @ 512 | gen @ 4096 |
|---|---:|---:|---:|---:|---:|
| with MTP layer | 764 | 658 | 10.09 | 10.07 | 9.67 |
| without (`--no-mtp`) | 793 | 709 | 9.93 | 10.02 | 9.88 |
| MLX (drops MTP) | 754 | 939 | -- | 9.20 | 9.18 |

**The MTP layer was never in play.** llama-bench does not load the MTP block, so both rows did identical work:

- `llama_model_default_params()` sets `load_mtp = false` (`src/llama-model.cpp:3400` in v0.8.0), and llama-bench has no option to change it.
- A verbose load of the MTP file prints `model has unused tensor blk.64.… -- ignoring` for all 15 block-64 tensors ([log](runs/llamacpp-0.8.0/loadcheck-27b-bf16-mtp-verbose.log)).
- The qwen35 graph notes that MTP layers are "not executed in the main pass" (`src/models/qwen35.cpp:158`).

I first wrote that dropping the layer sped up prefill by 4-8%. That was wrong: the gap is run-to-run variance.

That makes the two rows an accidental A/A test. Two invocations of the same computation, about an hour apart, differed by:

- **Prefill:** 4% at 512 tokens and 8% at 4,096.
- **Generation:** at most 2%.

The two bit-identical Q8_0 files (mine and Ollama's, below) agree: 1% apart at 512 tokens, 3% at 4,096, and 1% in generation. So for llama.cpp on this machine:

- Prefill differences under about 8% are not resolvable from one run each.
- Generation differences under about 2% are not resolvable either.

Taking both runs into account, the 27B comparison with MLX is:

- **Generation:** llama.cpp is 9% faster at 512 context and 5-8% faster at 4,096.
- **4,096-token prefill:** MLX is 1.3-1.4x faster.

Raw files are `runs/llamacpp-0.8.0/qwen3.8-27b-bf16-nomtp-*.json` and [the conversion log](runs/convert-Qwen3.8-27B-nomtp.log).

## Follow-up: quantizing Qwen's BF16 myself

I quantized each BF16 GGUF to Q8_0 and Q4_K_M with Homebrew `llama-quantize` 0.8.0, using no importance matrix ([run_followups.sh](run_followups.sh)). The 27B quants were made from the GGUF that keeps the MTP layer, which matches the layout of Ollama's file. Each quant then ran through the earlier report's benchmark command, `llama-bench -ngl 99 -fa 1 -p 512,4096 -n 128 -r 5`. Figures are medians of 5, in tok/s.

| Model | Quant | Source | Tensor GB | pp512 | pp4096 | tg128 |
|---|---|---|---:|---:|---:|---:|
| Coder 30B-A3B | Q8_0 | mine | 32.5 | 3,611 | 2,916 | 115.8 |
| | Q4_K_M | mine | 18.6 | 3,169 | 2,558 | 153.9 |
| | Q4_K_M | Ollama | 18.6 | 3,560 | 2,908 | 154.4 |
| Qwen3.8-27B | Q8_0 | mine | 29.0 | 818 | 693 | 18.8 |
| | Q8_0 | Ollama | 29.0 | 813 | 717 | 18.9 |
| | Q4_K_M | mine | 16.8 | 626 | 626 | 26.5 |

**Ollama's `qwen3.8:27b-q8_0` is a plain Q8_0 of Qwen's official weights.** Its file hash differs from mine, but all 866 tensors are bit-identical. I checked by reading every tensor with llama.cpp's `gguf-py` and comparing SHA-256 hashes. Only the metadata differs.

**Ollama's `qwen3-coder:30b` is not the same file as my Q4_K_M:**

- **Tensors.** All 579 tensor names match. Only the 241 F32 tensors are bit-identical; the 338 quantized tensors hold different values.
- **Quant types.** 577 of 579 match. The other two are swapped: `blk.9.ffn_down_exps` and `blk.11.ffn_down_exps` are Q4_K and Q6_K in mine, Q6_K and Q4_K in Ollama's. That points to a different version of llama-quantize's Q4_K_M layer-selection rule, not a different quant scheme.
- **Metadata.** The files were also made by a different pipeline:
  - `qwen3moe.feed_forward_length` is 6144 in mine and 5472 in Ollama's.
  - The embedded chat templates differ: 6,211 characters vs 6,722, opening with different macros.
  - Mine carries Qwen's `general.sampling.*` defaults. Ollama's carries `general.parameter_count` and `expert_shared_feed_forward_length = 0`.
- **Importance matrix.** Neither file records an imatrix key, but a missing key does not prove no imatrix was used.

The different chat template suggests Ollama converted from an earlier revision of Qwen's repo or with an earlier converter. I can't tell which, or whether the tensor values differ for that reason or because of the quantizer version.

**Speed.** Generation speed is the same (153.9 vs 154.4 tok/s). My file's prefill was 11-12% slower, which is larger than the A/A noise above, but the runs were not controlled:
- Each of my quant benchmarks started 1-2 seconds after `llama-quantize` finished, with no cooldown. The Coder Q4_K_M quantize itself ran for 82 seconds.
- The Ollama baselines ran about 10.5 hours earlier.

I did not re-run under matched conditions. My 27B Q8_0 4,096-token prefill row is also noisy, with a 6.0% standard deviation and trials falling from 737 to 624.

My own Q4_K_M 27B, which Ollama doesn't ship, generates at 26.5 tok/s, 1.4x the Q8_0. Prefill drops to 626 tok/s at both lengths. Coder at Q8_0 generates at 116 tok/s. This benchmark measures neither quant's quality loss.

## BF16 vs the quantized files, both in llama.cpp 0.8.0

The quantized rows come from Ollama's blobs ([runs/llamacpp-0.8.0](runs/llamacpp-0.8.0/)). These numbers come from the same llama.cpp build on the same machine on the same day, so they are a cleaner comparison than the cross-runtime Ollama figures in the earlier report. Figures are medians of 5.

| Model | Weights | Tensor GB (llama-bench) | pp512 | pp4096 | tg128 (depth 0) |
|---|---|---:|---:|---:|---:|
| Qwen3-Coder 30B-A3B | BF16 (Qwen) | 61.1 | 2,628 | 2,463 | 75.2 |
| | Q4_K_M (Ollama) | 18.6 | 3,560 | 2,908 | 154.4 |
| Qwen3.8-27B | BF16 (Qwen) | 54.6 | 764 | 658 | 10.1 |
| | Q8_0 (Ollama) | 29.0 | 813 | 717 | 18.9 |

BF16 generates 2.1x slower for Coder (154.4 / 75.2) and 1.9x slower for the 27B (18.9 / 10.1).

The dense 27B reads every weight for each generated token. Multiplying llama-bench's model size by tok/s gives the same effective rate for both precisions: 54.6 GB × 10.09 ≈ 551 GB/s for BF16, and 29.0 GB × 18.9 ≈ 548 GB/s for Q8_0. Both sizes include the MTP block that llama-bench never loads, about 0.85 GB in BF16 and half that in Q8_0. Excluding it lowers both rates by 1-2%. So its generation is memory-bandwidth-bound, and the slowdown equals the size ratio.

Coder is a mixture-of-experts model, and both of its files read the same active experts per token. Its bytes per token should therefore scale by roughly the 3.3x file-size ratio, but generation slowed only 2.1x. That suggests Q4_K_M generation is limited by something besides bandwidth, possibly dequantization or expert routing. I did not profile it. This throughput benchmark does not measure the quality difference between BF16 and the quantized files.

## llama.cpp 0.7.0 → 0.8.0 on the existing GGUFs

Before converting anything, I re-ran the earlier report's command on the three Qwen GGUFs under 0.8.0. Figures are medians of 5: 0.7.0 from [../llamacpp-m5-benchmark/runs](../llamacpp-m5-benchmark/runs/), 0.8.0 from [runs/llamacpp-0.8.0](runs/llamacpp-0.8.0/).

| Model | pp512 | pp4096 | tg128 |
|---|---|---|---|
| Qwen3-Coder Q4_K_M | 3,601 → 3,560 | 2,915 → 2,908 | 154.4 → 154.4 |
| Qwen3.8-27B Q8_0 | 815 → 813 | 697 → 717 (+3%) | 18.95 → 18.9 |
| Qwen3.8-Flash-Next UD-Q3_K_XL | 934 → 1,057 (+13%) | 887 → 988 (+11%) | 49.2 → 50.5 (+3%) |

Flash-Next's prefill medians rose 11-13%, but the 0.7.0 baseline was the noisiest run in that report: per-trial values of 922-1,048 tok/s at 512 tokens, 5.5% standard deviation. The best trials differ by only about 2% (1,048 → 1,068 at 512, 982 → 1,004 at 4,096). So 0.8.0 is at least as fast on Flash-Next prefill, but I can't tell how much faster from one run each. Flash-Next's generation gain (+3%) is the steadier signal: both runs show a standard deviation of 0.2% or less. I have not traced which 0.8.0 change is responsible.

## Not in BF16: Flash-Next

Qwen3.8-Flash-Next's BF16 safetensors total 360.0 GB (360,000,192,888 bytes, the sum of the `.safetensors` file sizes in `Qwen/Qwen3.8-Flash-Next` at revision `de4b8e4d43b917e7706784d8bb445c9af86a3540`, per the Hugging Face tree API, queried 2026-10-31), nearly three times this Mac's 128 GB of memory, so I skipped it.

## Caveats

- **Throughput only.** I ran no output-quality or chat-template tests. Both tools time raw token streams with no template applied.
- **Flags have no exact equivalents.** llama.cpp ran with flash attention (`-fa 1`), and MLX has no matching flag. The two tools also define their prompt and generation timing boundaries in their own code. They line up in structure, but the code is not identical.
- **Conversion warning.** For the 27B, transformers 4.57.6 does not recognise the `qwen3_5` architecture. The converter warned about this, read `config.json` directly, and finished with exit code 0. It also logged `Unknown RoPE type: default` and wrote rope scaling type NONE with mrope sections `[11, 11, 10, 0]`. I have not checked whether that matches what MLX uses. I have not compared the GGUF's outputs against MLX's token-for-token.
- **Extra tensors.** Qwen3.8-27B's checkpoint also contains a vision tower and an MTP (multi-token prediction) layer. mlx-lm drops both on load (`sanitize` in `mlx_lm/models/qwen3_5.py`, lines 354 and 432-435). The GGUF leaves out the vision tower but keeps the MTP layer, as block 64, 15 tensors including 4 `nextn` ones ([27B log](runs/convert-Qwen3.8-27B.log)), because I did not pass `--no-mtp`. llama-bench skips the block at load, so neither runtime evaluates it (see the follow-up section). The file is larger than what llama.cpp actually reads: 54.6 GB as llama-bench counts it, against 53.8 GB without MTP. llama-bench's `model_size` and `model_n_params` count every tensor in the file, loaded or not. Ollama's Q8_0 27B reports the same 27,320,697,856 parameters, so it carries the block too.
- **Test conditions.** Each configuration ran as a single invocation, in an interactive desktop session, with no thermal state recorded. The MLX and llama.cpp runs were back to back, not interleaved.
- **Spread and drift.** Within each invocation, the standard deviation was at most 2.4% of the mean in every llama.cpp BF16 row except one: the 27B's 4,096-token prefill at `-ub 2048`, at 4.1%. Two of the longer runs decline steadily across trials, which looks like thermal or sustained-load decline, though I didn't record thermal state:
  - llama.cpp, 27B gen @ 4096: 10.03 → 9.50 tok/s
  - MLX, 27B prefill 4096: 971 → 931 tok/s

  Run-to-run variance was measured only by accident, through the A/A pairs in the follow-up section: up to 8% for prefill and 2% for generation. Treat the 3% Coder gen @ 4096 lead as marginal. The 5-10% generation leads and the 1.3x+ prefill gaps are larger than that.

## Reproduce

```bash
hf download Qwen/Qwen3-Coder-30B-A3B-Instruct --revision b2cff646eb4bb1d68355c01b18ae02e7cf42d120 --local-dir hf/Qwen3-Coder-30B-A3B-Instruct
hf download Qwen/Qwen3.8-27B --revision 1d4bf0f2ff6012fd82039f2fa52739d0dd7c60c0 --local-dir hf/Qwen3.8-27B
```

```bash
python -m mlx_lm.benchmark --model hf/<repo> -p 4096 -g 128 -n 5      # MLX, venv from requirements-mlx.txt
```

```bash
python llama.cpp/convert_hf_to_gguf.py hf/<repo> --outtype bf16 --outfile gguf/<repo>-BF16.gguf   # llama.cpp v0.8.0 tag, venv from requirements-convert.txt
```

```bash
llama-bench -m gguf/<repo>-BF16.gguf -ngl 99 -fa 1 -p 512,4096 -n 0 -r 5 -o json
```

```bash
llama-bench -m gguf/<repo>-BF16.gguf -ngl 99 -fa 1 -p 512,4096 -n 0 -b 2048 -ub 2048 -r 5 -o json
```

```bash
llama-bench -m gguf/<repo>-BF16.gguf -ngl 99 -fa 1 -p 0 -n 128 -d 0,512,4096 -r 5 -o json
```

```bash
./run_followups.sh   # --no-mtp 27B and the Q8_0 / Q4_K_M quants
```

[notes.md](notes.md) has the design rationale, hash checks, and full run log.

## Sources

All of these are point-in-time API responses, fetched on 2026-10-31.

- **Qwen publishes no GGUF for these models:** [HF model search, author=Qwen, "GGUF"](https://huggingface.co/api/models?author=Qwen&search=GGUF&limit=100).
- **Revisions, safetensors sizes and licenses:**
  - [Qwen3-Coder-30B-A3B-Instruct](https://huggingface.co/api/models/Qwen/Qwen3-Coder-30B-A3B-Instruct?blobs=true)
  - [Qwen3.8-27B](https://huggingface.co/api/models/Qwen/Qwen3.8-27B?blobs=true)
- **Per-file LFS SHA-256 values used for the download check**, from the HF revision API:
  - [Coder @ b2cff646](https://huggingface.co/api/models/Qwen/Qwen3-Coder-30B-A3B-Instruct/revision/b2cff646eb4bb1d68355c01b18ae02e7cf42d120?blobs=true)
  - [27B @ 1d4bf0f2](https://huggingface.co/api/models/Qwen/Qwen3.8-27B/revision/1d4bf0f2ff6012fd82039f2fa52739d0dd7c60c0?blobs=true)
- **Flash-Next size and revision:**
  - [file tree](https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next/tree/main)
  - [revision and safetensors metadata](https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next?expand[]=safetensors&expand[]=sha)
- **Homebrew llama.cpp 0.8.0 builds revision 8642541b:** [formulae.brew.sh](https://formulae.brew.sh/api/formula/llama.cpp.json), field `urls.stable.revision`.
- **Latest PyPI versions:** [mlx](https://pypi.org/pypi/mlx/json) and [mlx-lm](https://pypi.org/pypi/mlx-lm/json).
- **Converter source:** [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp), tag `v0.8.0`.
