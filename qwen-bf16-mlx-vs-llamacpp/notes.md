# Notes -- official Qwen BF16: MLX vs llama.cpp on the M5 Max

Question (Kody, 2026-10-31): download the stock Qwen models from Qwen directly instead of Ollama, run BF16, and compare MLX against llama.cpp on the same weights. Follow-up to [../llamacpp-m5-benchmark](../llamacpp-m5-benchmark/).

## Why this design

- Qwen publishes no GGUF for Qwen3-Coder-30B-A3B or Qwen3.8 (HF API search of `author=Qwen`, 2026-10-31: 54 GGUF repos, e.g. Qwen2.5-Coder sizes, Qwen3-30B-A3B, Qwen3-32B, Qwen3-Next-80B-A3B, Qwen3-VL, Qwen3-Coder-Next, but none for Qwen3-Coder-30B-A3B or any Qwen3.8 model; corrected after source-verifier). It does publish BF16 safetensors.
- MLX loads the safetensors directly. llama.cpp needs GGUF, so I convert with `convert_hf_to_gguf.py --outtype bf16`, which re-packages the weights without quantizing them.
- Same language-model weights in both runtimes: same math, not same bits (F32 upcasts and 27B value transforms, see the conversion entry below). The 27B checkpoint also has a vision tower (333 `visual` entries in `model.safetensors.index.json`) and `mtp.*` layers. mlx-lm drops both on load (`mlx_lm/models/qwen3_5.py:354`, `:432-435`); the GGUF drops the vision tower but keeps the MTP layer as `blk.64` `nextn` tensors (no `--no-mtp`). This is the first comparison in this repo where only the runtime changes.
- Qwen3.8-Flash-Next is excluded: BF16 is 360.0 GB of safetensors, far over the 128 GB of RAM.

## Environment

- MacBook Pro M5 Max, 128 GB, macOS 27.2 (26B123), AC power.
- llama.cpp upgraded with `brew upgrade llama.cpp`: 0.7.0 -> 0.8.0, ggml 0.27.0 -> 0.28.0 (`~/Documents/Codex/model-cache/qwen-official/brew-upgrade.log`). `llama-bench --version`: 0.8.0, build 11960, commit 8642541b2 (`runs/llamacpp-0.8.0/version.txt`).
- Converter source: `git clone --depth 1 --branch v0.8.0` -> HEAD `8642541b255bfb5dc39cd351a178be09013a55d6`, the same revision the Homebrew formula builds (formulae.brew.sh API `urls.stable.revision`).
- MLX: `mlx==0.32.4`, `mlx-lm==0.32.2` (latest on PyPI 2026-10-31) in a uv venv on Python 3.13.15, installed after Kody approved.

## Downloads

Into `~/Documents/Codex/model-cache/qwen-official/hf/`, with `hf download --revision <full sha>`:

| Repo | Revision | model_type | Size on disk |
|---|---|---|---|
| Qwen/Qwen3-Coder-30B-A3B-Instruct | b2cff646eb4bb1d68355c01b18ae02e7cf42d120 | qwen3_moe | 57 GiB (61.1 GB of safetensors per API) |
| Qwen/Qwen3.8-27B | 1d4bf0f2ff6012fd82039f2fa52739d0dd7c60c0 | qwen3_5 | 52 GiB (55.6 GB per API) |

Licenses: Apache-2.0 for both (HF `cardData.license`).

## Log

- llama.cpp 0.8.0 re-run of the three existing Qwen GGUFs (Ollama Q4_K_M Coder, Ollama Q8_0 27B, Unsloth Flash-Next UD-Q3_K_XL), same command as the 0.7.0 report: `-ngl 99 -fa 1 -p 512,4096 -n 128 -r 5`. Ran after the downloads finished, to avoid I/O noise.
- Result (medians of 5, 0.7.0 from `../llamacpp-m5-benchmark/runs/` vs 0.8.0 from `runs/llamacpp-0.8.0/`): Coder Q4_K_M and 27B Q8_0 unchanged within ~3% (tg128 154.4 -> 154.4, 18.9 -> 18.9). Flash-Next UD-Q3_K_XL pp512 933.5 -> 1056.6 (+13.2%), pp4096 887.3 -> 987.6 (+11.3%), tg128 49.2 -> 50.5 (+2.6%). One pass each; I have not traced which 0.8.0 change is responsible.
- Download integrity: all 16 (Coder) and 19 (27B) LFS files match the SHA-256 values from the HF API at the pinned revisions (`shasum -a 256 -c`, 0 mismatches).
- Environments created after Kody approved the PyPI install: `mlx-venv` (MLX 0.32.4, mlx-lm 0.32.2, Python 3.13.15) and `convert-venv` (torch 2.11.0, transformers 4.57.6, llama.cpp's bundled gguf-py). Frozen in `requirements-mlx.txt`, `requirements-convert.txt`.
- GGUF conversion attempt 1 failed: I ran the converter with `python -I`, which drops the script directory from `sys.path`, so `from conversion import ...` failed (`ModuleNotFoundError`). My error. The re-run without `-I` was denied by the auto-mode classifier; waiting on Kody.
- MLX BF16 runs: `python -m mlx_lm.benchmark --model hf/<repo> -p {512,4096} -g 128 -n 5` with `HF_HUB_OFFLINE=1`. It does a warmup, then 5 trials; generation is timed after the prompt, so `-p 4096` generation is at 4096 depth (unlike llama-bench `tg128`, which starts from empty context).
  - (means as printed by the tool; medians are in the later log entry) Coder 30B-A3B: p512 prompt 2614 tok/s, gen 70.5; p4096 prompt 5310, gen 67.0; peak memory 62.7 GB.
  - Qwen3.8-27B: p512 prompt 754, gen 9.20; p4096 prompt 944, gen 9.19; peak 54.9-57.2 GB.
- GGUF conversion (Kody approved the re-run without `-I`): `convert-venv/bin/python llama.cpp-v0.8.0/convert_hf_to_gguf.py hf/<repo> --outtype bf16`. Both exit 0. Coder: 61,095,804,992 bytes, 579 tensors (338 BF16 -> BF16, 241 BF16 -> F32). 27B: 54,657,734,208 bytes (506 BF16 -> BF16, 360 BF16 -> F32). F32 tensors: Coder = norms + MoE router `ffn_gate_inp`; 27B = norms, `ssm_a`, `ssm_conv1d`, `ssm_dt.bias`, `ssm_norm`. BF16 -> F32 is exact, but for the 27B the converter also transforms values (`conversion/qwen.py:406` `-exp(A_log)`, `:412` norm + 1, `:463-655` V-head reorder), so "same weights" means same math, not same bits (review finding I6). 27B log warns transformers 4.57.6 does not recognise `qwen3_5` and falls back to reading `config.json`; conversion completed. No vision tensors were written for the 27B (vision goes in a separate mmproj file, not made). The MTP layer was written (`blk.64.nextn.*`, review finding C2).
- llama-bench 0.8.0 on the BF16 GGUFs, two invocations per model: `-p 512,4096 -n 0 -r 5` (prefill) and `-p 0 -n 128 -d 0,512,4096 -r 5` (generation at depth 0/512/4096, so the 512/4096 depths match MLX's post-prompt generation). All with `-ngl 99 -fa 1`.
- BF16 llama-bench results (medians of 5): Coder pp512 2627.7, pp4096 2463.4, tg128 @d0 75.24, @d512 74.65, @d4096 68.73. 27B pp512 763.8, pp4096 658.0, tg128 @d0 10.09, @d512 10.07, @d4096 9.67.
- MLX medians recomputed from the per-trial lines (the tool prints means): Coder prompt 2624.9 (p512) / 5310.0 (p4096), gen 70.57 / 66.99. 27B prompt 754.1 / 939.2, gen 9.20 / 9.18.
- Batch-size mismatch: llama-bench JSON shows `n_batch 2048, n_ubatch 512`; `mlx_lm/benchmark.py:65-67` defaults `--prefill-step-size` to 2048. Re-ran llama.cpp prefill with `-b 2048 -ub 2048` (`*-pp-ub2048.json`): Coder pp512 2900.8, pp4096 3454.6; 27B pp512 732.5, pp4096 622.9. So the step size explains part of the Coder pp4096 gap (2463 -> 3455 vs MLX 5310), none of the 27B's.
- MLX `prompt_tps` = prompt length / time to first token, which includes a single-token step for the last prompt token and sampling (`mlx_lm/generate.py:437-466`, `:736-737`; review finding I1). Estimated adjusted prefill, subtracting 1/gen_tps: Coder 2825 (p512) / 5413 (p4096), 27B 896 / 963. Estimate only.
- Flash-Next size source (review finding I8): `https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next/tree/main`, sum of `.safetensors` sizes = 360,000,192,888 bytes; `?expand[]=sha` gives revision de4b8e4d43b917e7706784d8bb445c9af86a3540 (safetensors metadata: 179,999,981,424 BF16 params).
- Follow-ups (Kody: "Push first then Go ahead", after pushing 58452d1), `run_followups.sh`, 15:06-15:18, all exit 0 (`runs/followups-progress.log`):
  - 27B `--no-mtp` reconversion: 851 tensors, 53.8 GB. llama-bench medians: pp512 792.6, pp4096 708.8, tg @d0 9.93, @d512 10.02, @d4096 9.88 (with MTP: 763.8, 658.0, 10.09, 10.07, 9.67).
  - Self-made quants from Qwen BF16 (llama-quantize 0.8.0, no imatrix; 27B from the MTP-included BF16): Coder Q8_0 pp512 3610.6 / pp4096 2916.0 / tg128 115.75; Coder Q4_K_M 3169.2 (cv 6.8%) / 2558.0 / 153.85; 27B Q8_0 818.3 / 692.8 (cv 6.0%) / 18.76; 27B Q4_K_M 626.5 / 625.7 / 26.46.
  - My script's `tr 'A-Z_' 'a-z'` turned `_` into `z` in the output names (q8z0, q4zkzm); renamed the files by hand to q8_0 / q4_k_m. Fixed the naming line in the script afterward (`tr A-Z a-z` only).
  - Tensor comparison (gguf-py GGUFReader, SHA-256 of each tensor's data): my 27B Q8_0 vs Ollama blob 2bb22714: 866/866 tensors identical (file SHA-256 differs: mine 0f6558065feb3d9b00cc32428c034d6f4398e4ab32873654a44f0079349753d9). My Coder Q4_K_M vs Ollama blob 1194192c: 579 common names, 241 identical (all F32), 2 type mismatches, no imatrix key in either; file SHA-256 mine 4531fa3aab537c41d83dadbd33271afb996165bfc668f33214d07ae51379d3ce
- Follow-up review FC1, confirmed: llama-bench never loads the MTP block (`load_mtp=false`, `src/llama-model.cpp:3400`; verbose load prints 15 `model has unused tensor blk.64.* -- ignoring` lines, `runs/llamacpp-0.8.0/loadcheck-27b-bf16-mtp-verbose.log`). My "dropping MTP speeds prefill 4-8%" claim was wrong. The with/without-MTP pair is an A/A run: prefill differed 3.8% (512) and 7.7% (4096), generation <= 2.2%. The bit-identical Q8_0 pair (mine vs Ollama) differed 0.6% / 3.4% / 0.8%.
- Follow-up review minors: (1) `run_followups.sh` as run logged one exit status after the two no-MTP llama-bench calls, so the prefill call's own exit code was not recorded (its JSON parsed fine); the script now logs both. The naming fix (`tr A-Z a-z`) was also made after the run. (2) The script's final `sed -i` re-touches earlier run files, but only to redact home paths, which were already redacted. (3) 27B Q8_0 metadata differs from Ollama's blob 2bb22714 only outside tensor data; all 866 tensors are identical.
