# Source verification -- qwen-bf16-mlx-vs-llamacpp

Verified 2026-10-31 by the source-verifier agent against `README.md` and `notes.md` as of 15:23. Sources checked:

- `runs/llamacpp-0.8.0/*.json`: medians of `samples_ts` recomputed for every row. Standard deviation is `stddev_ts / avg_ts`, the same basis as the README.
- `runs/mlx/*.txt`: medians of the 5 per-trial lines.
- `runs/convert-*.log` and `runs/quantize-*.log`, read after `tr '\r' '\n'`.
- Installed `mlx_lm` 0.32.2 source (`benchmark.py`, `generate.py`, `models/qwen3_5.py`).
- llama.cpp v0.8.0 checkout (`conversion/qwen.py`, HEAD `8642541b255b...`, tag `v0.8.0`).
- The local model cache: GGUF file sizes, HF `config.json`, `model.safetensors.index.json`, `*.lfs.sha256`, `brew-upgrade.log`, and venv Python versions.
- Hugging Face API (model info, `tree/main`, author search), the formulae.brew.sh API, and PyPI JSON, all queried 2026-10-31.
- `../llamacpp-m5-benchmark/` README and runs.

No benchmarks were run. Two read-only checks were re-run independently:

- `shasum -a 256 -c` on all 35 LFS files: 35 OK, 0 failures.
- A gguf-py tensor-by-tensor SHA-256 comparison of my quants against the Ollama blobs, using the convert venv's Python with `-I`.

## ❌ Claims that don't match their source

- **notes.md:7** says the HF API search of `author=Qwen` shows "GGUF repos only for Qwen2.5-Coder sizes and Qwen3-Coder-Next". The same search, `api/models?author=Qwen&search=GGUF` and `&filter=gguf`, returns 54 GGUF repos. Besides the Qwen2.5-Coder sizes and `Qwen3-Coder-Next-GGUF`, they include:
  - `Qwen3-30B-A3B-GGUF`, `Qwen3-32B-GGUF`, `Qwen3-235B-A22B-GGUF`, and `Qwen3-{0.6,1.7,4,8,14}B-GGUF`
  - `Qwen3-Next-80B-A3B-{Instruct,Thinking}-GGUF`
  - `Qwen3-VL-*-GGUF` (12 repos) and `Qwen3-Embedding-*-GGUF`
  - `Qwen2.5-*-Instruct-GGUF`, `Qwen2-*`, `Qwen1.5-*`, `QwQ-32B-GGUF`, and `CodeQwen1.5-7B-Chat-GGUF`

  The headline claim is correct: there is no GGUF for Qwen3-Coder-30B-A3B-Instruct or any Qwen3.8 model. Only the parenthetical is wrong. A suggested fix: "no GGUF repo for Qwen3-Coder-30B-A3B or any Qwen3.8 model; the closest are Qwen3-30B-A3B-GGUF and Qwen3-Coder-Next-GGUF".

## ⚠️ Imprecise, inconsistent, or not exactly reproducible

These are paraphrase-level or basis issues. None of them changes a conclusion.

1. **README.md:10, the summary mixes baselines.**
   - The 4,096-token claim uses no-MTP llama.cpp for the 27B (939/709 = 1.32x) and matched batch for Coder (5310/3455 = 1.54x).
   - The 512-token claims use the with-MTP GGUF at default batch. "MLX's 27B prefill is about 17% faster" is 896/764 = 1.17. Against the no-MTP 793 it is 896/793 = 1.13 (about 13%). Against ub 2048's 732.5 it is 1.22.
   - "Coder is about even" at 512 holds against ub 512 (2625 vs 2628). At the matched ub 2048 that the 4,096 claim uses, llama.cpp leads by 11% as measured (2901 vs 2625) and by about 3% after the MLX adjustment (2901 vs 2825).

   Each figure is correct for its own basis, but the summary switches basis between sentences.
2. **README.md:146, "the 1.4x+ prefill gaps"** predates the no-MTP result. The README's own no-MTP 27B 4,096 gap is 1.3x (README.md:73, :10).
3. **README.md:49-52 and notes.md:45, the adjusted prefill table.** The text says to subtract one generation step (1/gen tok/s) from the time. Applied to `P` tokens, that gives 2830 / 5415 / 898 / 963. The README's 2825 / 5413 / 896 / 963 reproduce exactly only with `(P-1) / (P/prompt_tps - 1/gen_tps)`, which counts only the batched-chunk tokens. That is a defensible choice, and it matches `generate.py:437-439`, which leaves the last token out of the batched loop. The README does not state it. The difference is under 0.3%.
4. **README.md:23 and notes.md:40, "reorders the V heads of the linear-attention layers (lines 465-618)".** `_LinearAttentionVReorderBase` starts at `conversion/qwen.py:463`, its docstring is 465-475, and its `modify_tensors` runs 602-655. After line 618, the code also reorders `in_proj_z` (621-623), `in_proj_b`/`in_proj_a` (625-627), `A_log`/`dt_bias` (629-636), `conv1d` (638-644), and `out_proj` (646-653). A better cite is `463-655`, or `602-655` for the per-tensor transforms. Lines 406 (`-torch.exp`) and 412 (`+ 1` on norms) are exact. `Qwen3_5TextModel` (:676) inherits from `_LinearAttentionVReorderBase`, which inherits from `Qwen3NextModel`, so both transforms apply to the 27B.
5. **README.md:23, "MLX adds the norm +1 at load time (`qwen3_5.py:371`)".** This is correct, but it is conditional. Line 371 sits inside `if has_unsanitized_conv1d` (:369). It fires here because the raw HF checkpoint stores `conv1d.weight` as `[10240, 1, 4]` (checked in the shard 1 safetensors header), so the last dim is not 1. Also, the +1 applies only to `input_layernorm`, `post_attention_layernorm`, `model.norm`, and `q_norm`/`k_norm` (:359-365). The converter applies it to every `norm.weight` except `linear_attn.norm.weight` (:411). The two sets are probably equivalent, but I have not verified that tensor by tensor.
6. **Two sizes for one 27B GGUF.** README.md:18 says "54.7 GB". That is the file size, 54,657,734,208 bytes. README.md:62, :110, and :140 say "54.6 GB". That is the llama-bench `model_size`, 54,646,738,944, and the converter's `total_size = 54.6G`. Both are correct for their basis, but :140 calls it "the 54.6 GB GGUF". The no-MTP GGUF is 53.8 GB on both bases (file 53,808,282,240; tensors 53,797,287,936).
7. **README.md:129, "about 5% standard deviation"** for the 0.7.0 Flash-Next pp512. The JSON gives 5.55%, and pp4096 is 4.81%. "About 5-6%" or "5.6%" is closer.
8. **README.md:126, "18.9 → 18.9"** for the 27B Q8_0 tg128. The 0.7.0 median is 18.95, and the earlier report printed 19.0 (mean ± sd, `../llamacpp-m5-benchmark/README.md:20`). Rounding the median of 18.95 to 18.9 is fine, but a reader comparing against the earlier README will see 19.0.
9. **README.md:38, :49, :51, and :56 give "733"** for the 27B ub 2048 pp512. The median is 732.48, which rounds to 732. notes.md:44 correctly says 732.5.
10. **README.md:140, "block 64 with `nextn` tensors (15 log lines)".** The log has 15 `blk.64.*` lines, and only 4 of them are `nextn.*` (`eh_proj`, `shared_head_norm`, `enorm`, `hnorm`). The other 11 are ordinary attention/FFN/norm tensors. The count of 15 matches 866 − 851. The wording suggests 15 `nextn` lines.
11. **README.md:86, the 27B Q8_0 (mine) pp4096 693.** This row has a 6.0% standard deviation. notes.md:49 records it, but README.md:98 flags only the Coder Q4_K_M 512-token noise (6.8%).
12. **Cross-link scope.** Neither README.md nor notes.md links to `../stock-qwen-m5-benchmark/`. The only sibling link is `../llamacpp-m5-benchmark/`, which resolves (see ✅).

## ✅ Verified claims

### llama-bench medians (`runs/llamacpp-0.8.0/*.json`, median of `samples_ts`)

- All BF16 rows, README.md:34-43 and :108-111, and notes.md:42:
  - Coder: pp512 2627.71 / pp4096 2463.43 at ub 512, and 2900.81 / 3454.64 at ub 2048. tg d0/d512/d4096 75.24 / 74.65 / 68.73.
  - 27B: 763.84 / 657.99 at ub 512, and 732.48 / 622.88 at ub 2048. tg 10.09 / 10.07 / 9.67.
  - All runs used `-ngl 99 -fa 1`, `n_batch 2048`, and `n_ubatch 512` (2048 for the ub2048 files).
- No-MTP 27B, README.md:67 and notes.md:48: 792.58 / 708.84 / 9.93 / 10.02 / 9.88. There are 851 tensors (`n_tensors = 851` in the log), and `model_size` is 53.8 GB. `model_n_params` is 26,895,998,464, compared with 27,320,697,856 with MTP.
- Self-made quants, README.md:83-88 and notes.md:49:
  - Coder Q8_0: 3610.57 / 2916.04 / 115.75.
  - Coder Q4_K_M: 3169.23 (sd 6.84%) / 2558.03 / 153.85.
  - 27B Q8_0: 818.26 / 692.80 (sd 6.02%) / 18.76.
  - 27B Q4_K_M: 626.48 / 625.74 / 26.46.
  - Tensor sizes 32.5 / 18.6 / 29.0 / 16.8 GB.
- Ollama rows: Coder Q4_K_M 3559.98 / 2907.98 / 154.40, and 27B Q8_0 813.37 / 716.53 / 18.91. The `model_filename` values are blobs `sha256-1194192c...` and `sha256-2bb22714...`, matching notes.md:51 and `../llamacpp-m5-benchmark/README.md:32`.
- Every percentage and ratio checked is correct:
  - README.md:10, :34-41, :54, :56, :58, :70-73, :100, :113, :115-117, and :125-127.
  - Spot values: 2.16x, 1.54x, +5.8%, +2.6%, 1.43x, +9.5%, +5.4%, +3.8%, +7.7%, 1.41x, 2.05x, and 1.87x.
  - 54.65 GB × 10.09 = 551, 29.04 × 18.91 = 549, and 61.09 / 18.55 = 3.29.
- Spread, README.md:142-144: the maximum BF16-row standard deviation is 2.40% (27B tg @ 4096), with the one exception at 4.13% (27B pp4096, ub 2048). The 27B tg @ 4096 samples run [10.03, 10.01, 9.67, 9.65, 9.50]. The MLX 27B p4096 trials decline from 971.1 to 930.8.
- Build: every JSON records build 11960 and commit 8642541b2, matching `version.txt` (README.md:23, notes.md:15).

### MLX (`runs/mlx/*.txt`)

- Per-trial medians, README.md:34-41 and notes.md:43: Coder 2624.913 / 5309.977 prompt and 70.574 / 66.986 gen. 27B 754.141 / 939.224 prompt and 9.198 / 9.178 gen.
- The printed means at notes.md:38-39 match the `Averages:` lines.
- Peak memory, README.md:19: 62.272-62.675 (Coder) and 54.891-57.232 (27B).
- One generation step is 16.0% of the 27B p512 prefill time (README.md:54).

### mlx_lm source citations (installed 0.32.2)

- `benchmark.py:65-67`: `--prefill-step-size`, default 2048 (README.md:56, notes.md:44). With batch_size 1 it uses `stream_generate` (:128-147), and it warms up once before the trials (:153).
- `generate.py:437-466`: the loop prefills while more than 1 token remains, then `_step` runs on the last token (:465) (README.md:45).
- `generate.py:736-737`: `prompt_tps = prompt.size / prompt_time`, measured at the first token.
- `:753-754`: `generation_tps = (n+1)/(time since first token)`, so 128 tokens are timed over 127 steps, which supports the +0.8% bias (README.md:54).
- `models/qwen3_5.py`:
  - :354 drops `mtp.` keys.
  - :432-435 skip `vision_tower` and `model.visual`.
  - :371 adds the norm +1 (see ⚠️ 5 for the condition).
  - :189 passes `self.A_log` raw to `gated_delta_update`.

### llama.cpp converter and logs

- Coder, README.md:23 and notes.md:40:
  - 579 tensors: 338 BF16→BF16 and 241 BF16→F32.
  - The F32 tensors are `attn_norm`, `ffn_norm`, `attn_q_norm`, `attn_k_norm`, `output_norm`, and `ffn_gate_inp` (48 each, plus output).
  - The file is 61,095,804,992 bytes (61.1 GB).
- 27B:
  - 866 tensors: 506 BF16 and 360 F32.
  - The F32 set is the norms plus 48 each of `ssm_a`, `ssm_conv1d`, `ssm_dt.bias`, and `ssm_norm`.
  - No-MTP: 851 tensors (498 + 353).
- Log contents, README.md:139 and notes.md:40:
  - transformers `qwen3_5` not recognized, followed by "Trying to load config.json instead".
  - `Unknown RoPE type: default`, `rope scaling type = NONE`, and `mrope sections: [11, 11, 10, 0]`.
  - "Model successfully exported".
  - No vision tensors were written, and `blk.64.nextn.*` is present.
- Architecture, README.md:17:
  - The 27B `config.json` `layer_types` has 48 `linear_attention` and 16 `full_attention` layers, with `mtp_num_hidden_layers` 1.
  - Coder is `qwen3_moe` with 128 experts, 8 per token.
- notes.md:9 and README.md:140: 333 `visual` keys and 15 `mtp.` keys in the index. The 27B BF16 and the Ollama Q8_0 JSONs both report `model_n_params` 27,320,697,856.
- README.md:79 and notes.md:49: the quantize logs show no imatrix. The `run_followups.sh` command passes none, and the gguf-py read finds no imatrix key in any of the four files compared.
- notes.md:16: the local checkout is HEAD `8642541b255bfb5dc39cd351a178be09013a55d6`, `git describe` gives `v0.8.0`, and formulae.brew.sh `urls.stable.revision` is identical.

### Independent re-checks

- **Downloads, README.md:21 and notes.md:34.** The `.lfs.sha256` lists have 16 (Coder) and 19 (27B) entries. Every entry equals the `lfs.oid` in the HF `tree/main` API at the pinned revisions (16/16 and 19/19). A fresh `shasum -a 256 -c` gives 35 OK and 0 failures.
- **README.md:90 and notes.md:51, the 27B Q8_0 against Ollama blob `2bb22714`.** 866/866 tensors match on name, type, and data SHA-256 (506 Q8_0 + 360 F32), and neither file has an imatrix key. My file's SHA-256 is `0f6558065feb3d9b...`.
- **README.md:94-96 and notes.md:51, the Coder Q4_K_M against Ollama blob `1194192c`.**
  - 579 tensors in common, 241 identical (all F32), and 338 non-F32 tensors that all differ.
  - 2 type mismatches: `blk.9.ffn_down_exps` (mine Q4_K, Ollama Q6_K) and `blk.11.ffn_down_exps` (mine Q6_K, Ollama Q4_K). That swap suggests a different quant-mix rule or llama.cpp version, but this is not proof.
  - No imatrix keys. My file's SHA-256 is `4531fa3aab537c41...`.

### Hugging Face, PyPI, Homebrew, and the system

- Revisions, README.md:16 and :151-152 and notes.md:25-26: the API `sha` for Coder is `b2cff646eb4bb1d68355c01b18ae02e7cf42d120` and for the 27B is `1d4bf0f2ff6012fd82039f2fa52739d0dd7c60c0`. Both have `cardData.license` `apache-2.0` (notes.md:28).
- Safetensors totals: Coder 61,066,575,656 bytes (61.1 GB) and 27B 55,563,006,776 bytes (55.6 GB). On disk, `du` reports 57G and 52G (notes.md:25-26).
- Flash-Next, README.md:133 and notes.md:46:
  - 131 `.safetensors` files summing to 360,000,192,888 bytes.
  - `?expand[]=sha` returns `de4b8e4d43b917e7706784d8bb445c9af86a3540`.
  - The safetensors metadata gives BF16 179,999,981,424 (plus 35 I64).
- `requirements-mlx.txt` pins mlx 0.32.4 and mlx-lm 0.32.2, and both are the latest on PyPI today (notes.md:17). `requirements-convert.txt` pins torch 2.11.0 and transformers 4.57.6 (notes.md:35). Both venvs run Python 3.13.15.
- `brew-upgrade.log` shows llama.cpp 0.7.0 → 0.8.0 and ggml 0.27.0 → 0.28.0 (notes.md:15).
- `sw_vers` reports macOS 27.2 (26B123) (README.md:8). I did not verify AC power.
- `runs/followups-progress.log` shows 15:06:44-15:18:36, every step exit 0, and the `q8z0`/`q4zkzm` names. The script now uses `tr 'A-Z' 'a-z'` (notes.md:47-50). Commit `58452d1` exists in the repo.

### Cross-links

- `../llamacpp-m5-benchmark/` and `../llamacpp-m5-benchmark/runs/` resolve (README.md:8, :121, notes.md:3, :33).
- That report did run Ollama's quantized copies with `llama-bench -ngl 99 -fa 1 -p 512,4096 -n 128 -r 5` on 0.7.0, build 11669 (its README.md:8, :14, :69).
- 0.7.0 medians, README.md:125-127 and notes.md:33: Coder 3600.80 / 2915.24 / 154.42, 27B 814.99 / 697.27 / 18.95, and Flash-Next 933.46 / 887.26 / 49.25.
- README.md:129: the Flash-Next pp512 per-trial range is 922.1-1048.4, the best trials are 1048.4 → 1068.3 at 512 and 981.9 → 1004.0 at 4,096, and tg sd is 0.20% (0.7.0) and 0.06% (0.8.0).
- The Ollama tag names `qwen3-coder:30b` and `qwen3.8:27b-q8_0` match `../llamacpp-m5-benchmark/README.md:18, :20`.

## 🔍 Couldn't verify

- **README.md:8 "on AC power", README.md:141 "interactive desktop session", and notes.md:36 "denied by the auto-mode classifier".** These are session-state claims with no artifact in the repo.
- **notes.md:16, "the same revision the Homebrew formula builds".** The formula revision matches the checkout. I did not verify that the installed bottle was built from that revision beyond `version.txt`'s `commit 8642541b2`.
- **README.md:117, "possibly dequantization or expert routing".** This is labelled speculation and was not profiled. That is correct as stated.
