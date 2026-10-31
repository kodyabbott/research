# Adversarial review -- qwen-bf16-mlx-vs-llamacpp

Reviewed 2026-10-31 against the raw files in `runs/`, the 0.7.0 runs in `../llamacpp-m5-benchmark/runs/`, the installed mlx-lm 0.32.2 source, the llama.cpp v0.8.0 converter source, and the HF checkpoints in the local model cache. No benchmarks were re-run.

## What checked out

So the findings below read as targeted rather than blanket:

- Every MLX figure in README.md:34-41 matches the median of the five per-trial lines in `runs/mlx/*.txt` (2624.9, 5310.0, 70.57, 66.99; 754.1, 939.2, 9.198, 9.178). Peak-memory ranges in README.md:19 match.
- Every llama.cpp figure in README.md:34-43, 55-58 matches `median(samples_ts)` in `runs/llamacpp-0.8.0/*.json`. All rows show `build_commit 8642541b2`, `flash_attn 1`, `n_gpu_layers 99`, 5 samples.
- The ratios in README.md:34-41 (+11%, 2.2x/1.5x, +6%, +3%, 1.4x, +9%, +5%) are correct to the stated rounding.
- README.md:68-70 matches both run sets, and the 0.7.0 and 0.8.0 JSONs point at the same `model_filename` and `model_n_params`, so the comparison is on the same files.
- README.md:85's spread claim is arithmetically right: max stddev/avg is 2.40% except 27B pp4096 ub2048 at 4.13%.
- `mlx_lm/benchmark.py:65-67` does default `--prefill-step-size` to 2048 (README.md:45, notes.md:44).
- Converter tensor counts in notes.md:40 (338/241, 506/360) match the logs; GGUF byte sizes match the files on disk; SHA list line counts (16, 19) match notes.md:34; revisions match.
- No em dashes and no "the ask" in README.md, notes.md, requirements files, or root README.md:30. Root README.md:30's summary numbers match the project README.

## Critical (fix before publishing)

### C1. Unredacted home paths in three committed JSON files

`model_filename` contains a full `/Users/<user>/Documents/Codex/model-cache/...` path at lines 8, 54, and 100 of each of:

- `runs/llamacpp-0.8.0/qwen3-coder-30b-a3b-q4km-ollama.json`
- `runs/llamacpp-0.8.0/qwen3.8-27b-q8-ollama.json`
- `runs/llamacpp-0.8.0/qwen3.8-flash-next-ud-q3kxl.json`

That is 9 occurrences. The six BF16 JSONs in the same folder are already redacted to `/Users/<user>/`, as is `requirements-convert.txt` (`<model-cache>`) and the 0.7.0 runs in `../llamacpp-m5-benchmark/runs/`. These three were missed -- they are the 04:49-04:51 local re-runs, written before the redaction pass.

### C2. README says the 27B GGUF leaves out the MTP layers. It includes them.

README.md:83: "Qwen3.8-27B's checkpoint also contains a vision tower and MTP layers. The text-only GGUF leaves them out, and I did not check which ones mlx-lm loads." notes.md:9 says the same.

- `runs/convert-Qwen3.8-27B.log` writes a full 65th block: `blk.64.nextn.eh_proj.weight` {10240, 5120}, `blk.64.nextn.enorm/hnorm/shared_head_norm.weight`, plus `blk.64.attn_*`, `blk.64.ffn_{gate,up,down}.weight` {5120, 17408}. The log shows 65 `attn_norm` tensors for a 64-layer model.
- Cause: `conversion/qwen.py:287-347` (`_QwenMtpMixin`) remaps `mtp.*` to `blk.<N>.nextn.*` unless `no_mtp` is set. `Qwen3_5TextModel.__init__` (`qwen.py:680-685`) only sets `no_mtp` when the architecture is `Qwen3_5TextModel`; this checkpoint's `architectures` is `Qwen3_5ForConditionalGeneration`, so MTP stays in. The converter has a `--no-mtp` flag (`convert_hf_to_gguf.py:125`) that was not used.
- The "did not check which ones mlx-lm loads" part is checkable in one grep: mlx-lm drops both. `mlx_lm/models/qwen3_5.py:354` filters out `mtp.*`, and `qwen3_5.py:432-435` skips `model.visual`.

Consequences: the 54.6/54.7 GB "BF16 GGUF size" (README.md:18, 57) includes an MTP block MLX never loads, and that size feeds the file-size ratio argument in README.md:60. notes.md:9's "the first comparison in this repo where only the runtime changes" is not quite true. llama-bench almost certainly does not execute the nextn block, so throughput is probably unaffected -- but I have not verified that from llama.cpp source, and the README states the opposite of what the log shows.

## Important (should fix)

### I1. MLX's prefill timing includes an extra single-token step that llama-bench's does not

`mlx_lm/generate.py:437-466`: the prefill loop processes `N-1` tokens in chunks, then runs the last prompt token alone through `_step` and samples. `generate.py:733-737` stops the prompt clock only after that first token is produced. So MLX's `prompt_tps` includes one full weight pass at batch size 1 -- the cost of a decode step. llama-bench's `pp` test processes all N tokens in ubatches and has no such step.

Rough size of the bias, taking one decode step as 1/gen_tps (an estimate, not measured):

| | MLX prompt time | one decode step | MLX pp if removed |
|---|---:|---:|---:|
| Coder p512 | 195 ms | ~14 ms | ~2,830 (+8%) |
| 27B p512 | 679 ms | ~109 ms | ~900 (+18%) |
| Coder p4096 | 771 ms | ~15 ms | ~5,410 (+2%) |
| 27B p4096 | 4,361 ms | ~109 ms | ~963 (+3%) |

The 4,096-token conclusions survive and get stronger. The 512-token claims do not: README.md:10 "within 11% of each other" and the "≈" in README.md:34 and 38 are biased against MLX, most of all for the 27B, where MLX may actually lead llama.cpp's 764 by double digits. Conversely, `generate.py:754/768` reports `generation_tps = 128 / (time for 127 steps)`, overstating MLX generation by ~0.8%, so the llama.cpp generation leads are slightly conservative. README.md:81 says the timing boundaries "line up in structure" -- they don't, and the direction of each bias should be stated.

### I2. The bandwidth explanation in README.md:60 is wrong

"For the MoE Coder, only the active experts are read per token, so the file-size ratio overstates the bytes actually read." BF16 and Q4_K_M both read the same 8 of 128 experts per token, so the active fraction cancels: the bytes-read ratio is still about the file-size ratio (~3.3x). The active-expert argument cannot explain why the speed ratio is only 2.05x.

Estimated effective bandwidth (active params computed from `config.json`; the formula reproduces `model_n_params` 30,532,122,624 exactly for the total):

- Coder BF16: ~3.04B active params x 2 bytes = ~6.1 GB/token x 75.24 = ~458 GB/s
- Coder Q4_K_M: ~6.1 / 3.29 = ~1.85 GB/token x 154.4 = ~285 GB/s
- 27B BF16: 54.6 GB x 10.09 = ~551 GB/s; Q8_0: 29.0 GB x 18.91 = ~549 GB/s (both overstate slightly -- the embedding table, ~2.5 GB in BF16, and the MTP block are not read per token)

The 27B is bandwidth-bound at both precisions and its speed ratio (1.87x) matches its size ratio (1.88x) almost exactly. The Coder Q4_K_M is not bandwidth-bound -- it reaches ~60% of the bandwidth the BF16 run does, so something else (kernel/dispatch overhead at 154 tok/s, dequant cost) limits it. "roughly tracks the file-size ratio (3.3x and 1.9x)" is false for Coder; 2.05x does not roughly track 3.3x. Also: README.md:60 "2.0x for Coder" -- 154.40 / 75.24 = 2.052, which rounds to 2.1x.

### I3. Within-run drift and between-invocation variance are larger than the stddev caveat implies

README.md:85 cites stddev/mean. Several sample lists show monotonic drift, not noise:

- llama.cpp 27B tg @ d4096: `[10.03, 10.01, 9.67, 9.65, 9.50]`
- llama.cpp 27B pp4096 ub512: `[679, 654, 638, 659, 658]`; ub2048: `[681, 645, 622, 617, 623]`
- llama.cpp 27B Q8_0 pp4096: `[745, 724, 717, 703, 702]`
- MLX 27B p4096 prompt: `[971, 946, 939, 933, 931]`
- llama.cpp Coder tg @ d4096: `[65.99, 68.74, 68.73, 68.73, 68.73]` -- the first sample is below MLX's median (66.99)

That pattern looks like thermal or power-state decay under sustained 27B load (the 27B llama-bench runs went back to back, 20:09-20:16Z, per `test_time`). The MLX and llama.cpp runs were also not interleaved: MLX ran around 18:48-18:52Z (file mtimes), llama.cpp BF16 around 20:08-20:16Z. Thermal state was not recorded (README.md:85 admits this).

Between-invocation variance is also visible: Coder pp512 went from 2,628 (ub 512) to 2,901 (ub 2048), +10%, and 27B pp512 from 764 to 733, -4%. A 512-token prompt fits in one 512-token ubatch either way, so I expect these two configs to do nearly the same work; I have not confirmed that from llama.cpp source. If they do, run-to-run variance is 4-10%, which is larger than the +3% Coder gen @ 4096 lead (README.md:37) and comparable to the "≈" calls. With one invocation per configuration, README.md:10's "3-9% faster" should carry that caveat, and the +3% row in particular is weak.

### I4. README.md:45 "the larger micro-batch made no difference (658 vs 623)" -- it got slower

658 -> 623 is -5.3% at 4,096 tokens, and 764 -> 733 is -4.1% at 512. Given I3, the honest reading is "no improvement, possibly a small regression within run-to-run noise". As written, "no difference" rounds a regression to zero. Likewise README.md:47 "llama.cpp's barely moves" from 512 to 4,096 is true at ub 512 (-6%) but false at ub 2048 (2,901 -> 3,455, +19%), and README.md:47 "nearly doubles" for MLX is 2.02x -- it doubles.

### I5. The Flash-Next "+13% / +11%" (README.md:70) is measured against the noisiest baseline in the set

0.7.0 samples (`../llamacpp-m5-benchmark/runs/qwen3.8-flash-next-ud-q3kxl.json`): pp512 `[1048, 970, 924, 922, 934]` (stddev 5.6%), pp4096 `[880, 883, 887, 931, 982]` (4.8%). 0.8.0: pp512 `[1068, 1053, 1068, 1044, 1057]`, pp4096 `[1004, 1002, 988, 969, 959]`. The first 0.7.0 pp512 trial (1048) is within 2% of the 0.8.0 median, and the best trials differ by about 2% at both prompt lengths. The median comparison is valid arithmetic, but a skeptic will read it as a noisy baseline rather than a 0.8.0 improvement. README.md:72 "Only Flash-Next improved" needs that caveat, especially from one pass each. Separately, 27B Q8_0 pp4096 went 697 -> 717 (+2.9%) without annotation while Flash-Next tg's +2.6% gets "(+3%)" -- the annotation threshold is inconsistent.

### I6. "The converter copies BF16 tensors as-is and upcasts the norm-type tensors to F32, which is exact" (README.md:23, notes.md:9, notes.md:40) is an incomplete description

- Not only norms go to F32: Coder's `ffn_gate_inp.weight` (router, {2048, 128}) and the 27B's `ssm_conv1d.weight` ({4, 10240}) are 2-D F32 tensors. notes.md:40 "1-D norm/bias-type tensors" is wrong for both models.
- For the 27B, the converter changes values, not just dtype: `conversion/qwen.py:405-412` writes `ssm_a = -exp(A_log)`, adds 1 to `*norm.weight`, squeezes conv1d, and the `_LinearAttentionVReorderBase` class reorders linear-attention heads. These run in F32 after the upcast (`conversion/base.py:1229-1231`), so they should be numerically benign.
- MLX does the same norm reparameterization but, as far as I can tell, in BF16: `mlx_lm/models/qwen3_5.py:370-372` does `v + 1.0` on the BF16 array, which rounds to BF16, while the GGUF stores `w + 1` in F32. So "same weight values in both runtimes" (notes.md:9) is not strictly true for the 27B's norms. The effect is tiny and irrelevant to throughput, but the claim is made as fact.

### I7. Prefill comparison stops at llama.cpp's second-best plausible setting

Coder llama.cpp pp4096 rose 40% from ub 512 to ub 2048 (2,463 -> 3,455). `-b 4096 -ub 4096` was never tried. README.md:10 "MLX prefills 1.5x faster on Qwen3-Coder (after matching batch sizes)" holds for the tested settings. A skeptic will ask whether llama.cpp keeps scaling. Either run ub 4096 or say the 1.5x is at ub 2048, not at llama.cpp's best.

### I8. Unsourced figure: Flash-Next BF16 = 360.0 GB (README.md:76, notes.md:10)

No API output, log, or link backs this in the repo. It is plausible -- the Q3 GGUF reports 176.9B params, x 2 bytes = ~354 GB -- but README.md:76 states it to one decimal with no source. Cite the HF API call (repo, revision, field) or record the response in `notes.md`.

## Minor (nice to fix)

- **M1. GGUF size inconsistent.** README.md:18 says 54.7 GB (file bytes 54,657,734,208); README.md:57 says 54.6 GB (`model_size` 54,646,738,944). Same file. Pick one basis. Coder is 61.1 either way.
- **M2. Converter warning omitted.** README.md:82 says "The converter warned about this" and names only the transformers `qwen3_5` warning. The log also has `WARNING:hf-to-gguf:Unknown RoPE type: default`. The config's `rope_parameters` is `rope_type: default` with `mrope_section [11, 11, 10]` and `partial_rotary_factor 0.25`, so it is probably benign for text-only use, but this is a GGUF whose outputs were never compared with MLX (README.md:82), so list both warnings.
- **M3. Why transformers 4.57.6?** `requirements-convert.txt` pins transformers 4.57.6, which does not know `qwen3_5`, while `requirements-mlx.txt` has 5.22.1. The warning in M2 is self-inflicted. Say whether 4.57.6 came from llama.cpp's own requirements.
- **M4. "dense" understates the 27B (README.md:17).** The converter log shows 48 linear-attention (`ssm_*`) layers and 16 full-attention layers. That hybrid design is the obvious candidate for why the 27B's prefill responds differently to batch size than Coder's; "dense" hides it. Also, mlx-lm always uses fused SDPA, so README.md:81 "MLX has no matching flag" is technically true but implies a mismatch that may not exist.
- **M5. Reproduce section is incomplete (README.md:86-107).** It omits the `-b 2048 -ub 2048` prefill run that produces half of the prefill column, shows only `-p 4096` for MLX, and drops `HF_HUB_OFFLINE=1` (notes.md:37).
- **M6. notes.md:38-39 records MLX means as results** (2614, 70.5, 944, 9.19) without saying so; notes.md:43 later corrects to medians. Label line 38-39 as means or delete them, since a reader cross-checking README.md against notes.md hits 2,614 vs 2,625 and 944 vs 939.
- **M7. notes.md:9 is a garbled sentence.** "...and I did not check which of them mlx-lm loads -- the first comparison in this repo where only the runtime changes." The last clause does not attach to anything. It reads like a splice from an earlier draft. notes.md:36 "waiting on Kody" is also stale (resolved at notes.md:40).
- **M8. llama-bench `.log` files contain nothing useful.** All nine are exactly 4,358 bytes of Metal backend init; none shows model load, buffer sizes, or memory. Either say so or drop them.
- **M9. Environment claims have no committed evidence.** macOS 27.2 (26B123) and AC power (README.md:8), and the brew upgrade log referenced at notes.md:15, live outside the repo. A `sw_vers` / `pmset -g batt` capture in `runs/` would close that.
- **M10. Style consistency.** README.md uses Unicode `→` (lines 47, 62, 68-70), `≈` (34, 38), and `…` (16), while notes.md and root README.md:30 use ASCII `->`. These are not em dashes, so this is not a rule violation, but it is inconsistent. "recognise" (README.md:82, notes.md:40) is British spelling in an otherwise US-English repo. The "MLX 1.4x" cell in README.md:39 covers two llama.cpp numbers; against ub 2048 it is 1.5x.

## What a skeptic goes after first

1. C2 -- the README's own committed log contradicts its MTP claim.
2. I1 -- the 512-token "≈" verdicts rest on timers that charge MLX for an extra weight pass.
3. I2 -- the bandwidth paragraph's MoE explanation fails on arithmetic.
4. I3 -- single-invocation runs with visible drift support a +3% headline.

## Follow-up review

Reviewed 2026-10-31. Scope: README.md:60-100 (both follow-up sections), the changed sentences at README.md:10, :140 and :175-177, notes.md:47-51, and `run_followups.sh`, all from commit 92dc916. Checked against `runs/llamacpp-0.8.0/*nomtp*.json`, `*-self.json`, `*ollama.json` (median of `samples_ts`, cv = `stddev_ts/avg_ts`, plus `test_time`), `runs/convert-Qwen3.8-27B-nomtp.log`, `runs/quantize-*.log`, `runs/followups-progress.log`, the llama.cpp v0.8.0 source in `~/Documents/Codex/model-cache/qwen-official/llama.cpp-v0.8.0`, and a gguf-py spot check of both tensor comparisons (metadata of every tensor, data SHA-256 of 10-12 random tensors per pair). No benchmarks were run. The findings in the first review are not repeated.

### What checked out

- Every figure in both new tables (README.md:66-68, :83-88) matches the JSON medians: no-MTP 792.6 / 708.8 / 9.93 / 10.02 / 9.88; Coder Q8_0 3610.6 / 2916.0 / 115.75; Coder Q4_K_M 3169.2 / 2558.0 / 153.85 vs Ollama 3560.0 / 2908.0 / 154.40; 27B Q8_0 818.3 / 692.8 / 18.76 vs Ollama 813.4 / 716.5 / 18.91; 27B Q4_K_M 626.5 / 625.7 / 26.46. Tensor GB values match `model_size`. The cvs cited in README.md:98 (6.8%) and notes.md:49 (6.8%, 6.0%) are correct.
- Ratios are right to the stated rounding: prefill +3.8% / +7.7%; generation -1.6% / -0.5% / +2.2%; no-MTP vs MLX gen +8.9% / +7.6%; pp4096 939/709 = 1.32x; 26.46/18.76 = 1.41x.
- 851 tensors, 53.8G: `convert-Qwen3.8-27B-nomtp.log` final `gguf_writer` line; 0 `nextn` lines vs 15 in the original log. File on disk 53,808,282,240 bytes.
- All four quantize logs report `version: 0.8.0 (build 11960, commit 8642541b2)`; no imatrix lines.
- Progress log: 15:06:44-15:18:36, every step `exit 0`.
- Spot check, 27B Q8_0 vs blob 2bb22714: 866/866 names, identical type histogram (506 Q8_0, 360 F32), 10/10 sampled tensors byte-identical, including `blk.64.nextn.hnorm.weight`. Coder Q4_K_M vs blob 1194192c: 579/579 names, identical type histogram (289 Q4_K, 49 Q6_K, 241 F32), the sampled F32 tensors identical and every sampled quantized tensor different. Neither pair has an `imatrix` or `quantize.*` key. The README's tensor claims hold.

## Critical (fix before publishing)

### FC1. The llama.cpp source says llama-bench never loads or runs the MTP block, so the "4-8% prefill cost" has no mechanism

README.md:70 ("why the MTP block costs prefill time but not generation time"), README.md:140 ("A `--no-mtp` reconversion answers what the block costs: about 4-8% of llama.cpp's prefill"), and README.md:10 ("The 1.3x is with the MTP layer removed from the GGUF to match MLX") all attribute the speed difference to the block. The v0.8.0 source contradicts that:

1. `llama_model_default_params()` sets `load_mtp = false` (`src/llama-model.cpp:3400`). llama-bench builds its params from `llama_model_default_params()` (`tools/llama-bench/llama-bench.cpp:1243`) and has no MTP option (no `mtp`/`nextn` match anywhere in `tools/llama-bench/`).
2. `nextn_flags()` adds `TENSOR_SKIP` to the MTP tensor flags when `!ml.load_mtp` (`src/llama-model.cpp:3945-3946`). `qwen35.cpp:97-126` creates every block-64 tensor with those flags.
3. A `TENSOR_SKIP` tensor is logged as "model has unused tensor ... -- ignoring", subtracted from `size_data`, and returned as `nullptr` (`src/llama-model-loader.cpp:1188-1195`). The tensor is not created, so no backend buffer is allocated for it.
4. The main qwen35 graph loops `il < n_layer` and says so: "MTP/NextN layers are loaded as extra decoder blocks but not executed in the main pass" (`src/models/qwen35.cpp:158-159`). The `n_layer()` accessor is `n_layer_all - n_layer_nextn` (`src/llama-hparams.cpp:349`). The MTP file's header declares `qwen35.block_count = 65` and `qwen35.nextn_predict_layers = 1` (read with GGUFReader), so `n_layer()` is 64 and the skip in point 2 applies; the no-MTP file has `block_count = 64` and no nextn key. The hybrid KV/recurrent cache filters are `il < hparams.n_layer()` (`src/llama-model.cpp`, hybrid branch after line 3136). The MTP graph (`graph_mtp`, `qwen35.cpp:494+`) is built only for `LLAMA_CONTEXT_TYPE_MTP`, which llama-bench never creates.
5. `model_size` and `model_n_params` in the JSON come from `ml.n_bytes` / `ml.n_elements`, which are summed over every tensor in the file at index time (`src/llama-model-loader.cpp:594-595`, `src/llama-model.cpp:1368-1369`). That explains why the MTP file still reports 54.65 GB / 27,320,697,856 even though the loader drops 0.85 GB of it.

So in both runs the executed graph and the resident weights are the same 851 tensors. The only differences between the two GGUFs that llama-bench sees are metadata (e.g. `nextn_predict_layers`, the length of `qwen35.attention.recurrent_layers`) and a few mmap'd but unread bytes. I found nothing in that list that plausibly costs 8% of prefill. I did not trace every use of `n_layer_all` (for example, buffer sizing in the KV cache constructor at `src/llama-kv-cache.cpp:101` iterates it before filtering), so "no mechanism" means "none I found in a quick read," not "proved none exists." The 4,358-byte bench logs cannot confirm the skip, because llama-bench suppresses the loader warnings. A `llama-bench -v` or `llama-cli` load of the MTP file would show the 15 "unused tensor" lines and settle it.

What the data supports instead:

- The repo already contains an A/A control. The two 27B Q8_0 files are bit-identical in every tensor, and they ran 813 vs 818 at pp512 (0.6%) and 717 vs 693 at pp4096 (-3.4%). Cross-session differences of about 3% on pp4096 are therefore noise on byte-identical weights. The claimed 8% MTP effect at pp4096 is about twice that, from one invocation each, run an hour apart (`test_time` 20:09Z vs 21:08Z). The with-MTP pp4096 samples range 638-679; the no-MTP samples decline monotonically 734 → 695.
- The no-MTP prefill bench started 3 seconds after a 95-second conversion finished (progress log 15:08:19 exit; JSON `test_time` 21:08:22Z), so if anything its machine state was worse, not better. That makes the 512-token +3.8% (cv 0.1-0.4%) the hardest number to explain, and it should be reported as unexplained, not as "what the block costs."
- README.md:140 replaced "I have not checked whether llama-bench evaluates that block" with a causal claim, but the source answers the original question: it does not, in prefill or generation. "Nothing measurable in generation" is the expected outcome for a block that isn't run, and it says nothing about what the block would cost if it were.

Fix: say the source shows llama-bench 0.8.0 skips the MTP tensors at load and never runs them, so the original 27B comparison was already like-for-like with MLX on executed weights; report the no-MTP numbers as a second run of the same graph; state the 1.3-1.4x range at README.md:10 as run-to-run spread, not an MTP effect; and drop "I have not checked in the source" at README.md:70.

## Important (should fix)

### FI1. The Result paragraph mixes MTP and no-MTP figures selectively

README.md:10 updates the 4,096-token 27B prefill to "1.3-1.4x" using the no-MTP run, but keeps "llama.cpp generates tokens 5-9% faster" (the 5% is the with-MTP gen@4096; no-MTP gives 8%) and keeps "MLX's 27B prefill is about 17% faster" at 512 tokens (896 adjusted / 764 with MTP). Against the no-MTP 793 the same estimate is 13%, and as measured llama.cpp is now 5% faster than MLX's 754. The paragraph picks the no-MTP run where it changes the MLX lead and the with-MTP run everywhere else. Given FC1, the cleanest fix is ranges from both runs for every 27B figure: gen +8-9% / +5-8%, pp512 adjusted MLX +13-17%, pp4096 1.3-1.4x.

### FI2. Noise flagging in the quant table is inconsistent, and the self-quant runs have a new confound

- README.md:98 flags Coder Q4_K_M pp512 (cv 6.8%), but README.md:86-87 lists 27B Q8_0 pp4096 = 693 vs Ollama's 717 with no flag. That row has cv 6.0% and a monotone decline 737.2 → 706.9 → 692.8 → 687.9 → 624.0. It is the A/A pair from FC1, so its gap is pure noise, and the table presents it as a measurement.
- README.md:98 excuses the Coder prefill gap with "its 512-token run was noisy," but the 4,096-token run was not: 2558 vs 2908 (-12%), cv 2.0%. Per FI3, the two files have the same quant-type histogram, so no kernel-level reason for a 12% prefill gap is visible in the files either. The 512-token samples decline monotonically 3501 → 2939 (-16% within one invocation).
- Each self-quant bench started 1-2 seconds after its `llama-quantize` finished (progress log vs JSON `test_time`: Coder Q4_K_M quantize ended 15:14:23 after 82 s, bench started 21:14:24Z). The Ollama baselines ran at 10:49Z, about 10.5 hours earlier, in a different session. This isn't the generic single-run caveat from I3; it's a specific uncontrolled difference (a minute of full-load CPU work immediately before) between the two sides of every "mine vs Ollama" row. Either re-run the self quants cold and interleaved with the Ollama blobs, or say the prefill columns for "mine" vs "Ollama" can't be compared and only the generation columns agree.

### FI3. "I can't tell from the files" (README.md:98) understates what the files show

The two type mismatches are a swap: `blk.9.ffn_down_exps.weight` is Q4_K in Kody's file and Q6_K in Ollama's, and `blk.11.ffn_down_exps.weight` is Q6_K in Kody's and Q4_K in Ollama's. v0.8.0's Q4_K_M rule (`src/llama-quant.cpp:483-485`, applied at `:684-690`) is `use_more_bits(i, 48)` (the file's `qwen3moe.block_count` is 48) = `i < 6 || i >= 42 || (i - 6) % 3 == 2`, which selects layer 11 and not layer 9. Kody's file follows the v0.8.0 rule; Ollama's does not. That's direct evidence of a different quantizer build or layer-selection rule. The metadata adds more fingerprints of a different conversion pipeline (Kody's file is A, Ollama's is B):

- `qwen3moe.feed_forward_length` 6144 vs 5472
- `general.parameter_count` absent in B
- `general.sampling.*` (temp 0.7, top_k 20, top_p 0.8, repeat penalty 1.05) absent in B
- different `tokenizer.chat_template` (A starts with macro `render_extra_keys`, B with `render_item_list`), which points to a different revision of the HF chat template
- B lacks `tokenizer.ggml.add_eos_token`, `clean_spaces`, `normalizer.nfc`

Rewrite as "the files point to a different converter and quantizer build, and a different chat-template revision; whether the weights came from a different source revision is open." Separately, "Neither file records an imatrix key" (README.md:96) reads as evidence that neither used an imatrix. Older llama.cpp builds and Ollama's own quantizer don't write `quantize.imatrix.*` keys, so the absence proves nothing about B. Say so.

## Minor (nice to fix)

- **FM1. Name what metadata differs in the 27B pair (README.md:90).** Ollama's blob has `general.name` "Qwen3.8 27B 0814", `general.version` "0814", and no `qwen35.attention.recurrent_layers` key (Kody's has a 65-entry array), plus the same three tokenizer keys missing as in FI3. So a different, apparently older converter build produced byte-identical Q8_0 tensors. That strengthens the "plain Q8_0" claim and should be stated, because it also shows metadata differences don't imply weight differences, which matters for reading FI3.
- **FM2. The bandwidth paragraph (README.md:115) now overstates bytes read.** Per FC1, the 54.6 GB `model_size` includes 0.85 GB the loader drops (53.80 GB executed). 53.8 × 10.09 ≈ 543 GB/s, and the Q8_0 file carries the same block (about 0.45 GB at Q8_0). The conclusion survives, but the numbers in that sentence are file sizes, not bytes per token.
- **FM3. `run_followups.sh` is not the script that ran (README.md:79, :176).** notes.md:50 admits the `tr` fix, and `followups-progress.log` shows `q8z0` / `q4zkzm` names that the committed script cannot produce. Say in README.md that the committed copy has the naming fix, or keep the as-run version beside it.
- **FM4. `log "... exit $?"` after the two consecutive llama-bench lines (run_followups.sh:18-22) records only the second command's status**, so "all exit 0" (notes.md:47) is unverified for the no-MTP prefill bench. Its JSON is complete, so this is a script defect, not a data problem. `set -e` or a check per command would fix it.
- **FM5. The trailing `sed -i` (run_followups.sh:35) rewrites every pre-existing `runs/*.log` and `runs/llamacpp-0.8.0/*` file**, including ones committed by earlier runs. Harmless here, but a reproduction script that edits other runs' raw data in place is a provenance hazard. Scope it to the files the script wrote.
- **FM6. Truncated file hashes (notes.md:51).** "mine 0f6558065feb3d9b..." and "4531fa3aab537c41..." are 16 hex digits. Record full SHA-256 values; nobody can verify a prefix against a re-quantized file. The Ollama side is fine (the blob name is the hash).
- **FM7. No cooldown or interleaving in the script.** Even with FI2 fixed in prose, the script as written reproduces the confound: quantize, then bench immediately. Moving all benches after all quantizes, with the Ollama blobs in the same loop, would make the "mine vs Ollama" rows a real comparison.

## What a skeptic goes after first (follow-up material)

1. FC1. The README attributes a 4-8% prefill change to a block that, according to llama.cpp's own source, llama-bench never loads, and the repo's own bit-identical A/A pair shows 3% swings.
2. FI2. The "mine vs Ollama" prefill gaps come from runs started seconds after a quantize job and 10 hours after the baselines, and the noisiest row isn't flagged.
3. FI3. "I can't tell from the files" when the files show a quantizer-rule difference and a different chat template.
