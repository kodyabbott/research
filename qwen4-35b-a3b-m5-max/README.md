# Qwen4-35B-A3B on an M5 Max with 128 GB

<!-- AI-ASSISTED-NOTE -->
> [!NOTE]
> Kody Abbott directed this [AI-assisted research](../README.md). OpenAI Codex ran the local tests and drafted this report.
<!-- /AI-ASSISTED-NOTE -->

**December 14, 2026.** The local 8-bit MLX conversion generated **69.95 tokens/s** with a 128-token prompt. With 8,192 input tokens, it generated **61.72 tokens/s**. For the same 512-token output budget, median elapsed time went from 7.50 to 11.85 seconds, including prompt processing.

| Input tokens | Prompt processing (tok/s) | Generation (tok/s) | Generation range (tok/s) | Elapsed (s) | Peak MLX memory (GB) |
|---:|---:|---:|---:|---:|---:|
| 128 | 741 | 69.95 | 69.39–70.11 | 7.50 | 61.0 |
| 2,048 | 2,493 | 65.64 | 63.13–65.94 | 8.63 | 63.0 |
| 8,192 | 2,296 | 61.72 | 61.36–62.05 | 11.85 | 63.1 |

[Raw measurements](benchmark.csv) · [Console output](run.txt) · [Benchmark script](benchmark.py) · [Run notes](notes.md)

Each row summarizes three runs. The table gives medians except for the min–max range and highest peak memory. A separate **2,048-token response** from the 128-token prompt ran at **69.26 tokens/s** and took **29.75 seconds** end to end. That was one run.

## What the test measures

The [runner](benchmark.py) loaded the model once, warmed it up with 64 output tokens, then cycled through the three prompt sizes in ascending order three times. Each request asked for a Python file-processing tutorial. Repeated project instructions padded the prompts to length. Generation used temperature zero, thinking off and standard decoding without the optional multi-token predictor.

MLX-VLM 0.8.4 includes time to the first output token in prompt processing. It divides the full output count by the time after that first token to report generation speed (see installed `mlx_vlm/generate/dispatch.py`, lines 1151–1154 and 1214). The elapsed timer covers the generation call through GPU synchronization. It excludes model loading and prompt construction. Peak memory counts MLX allocations in decimal GB.

The [power source changed](notes.md) during the session. Fixed run order, different generated text and repeated padding make this a throughput sample for one machine and workload. It cannot isolate the effect of prompt length or measure coding quality.

## Reproduce the run

The [source](https://huggingface.co/Qwen/Qwen4-35B-A3B/tree/c93e56b88723044caa5fb44d752795e41f7a0cc8) is Qwen's BF16 checkpoint. MLX-VLM 0.8.4 and MLX 0.32.5 produced [12 shards totaling 59.88 GB](conversion.txt) with 8-bit affine quantization, group size 64. Some tensors remain in BF16. The [hashes](weights.csv) identify the exact files tested.

Use a fresh copy of this folder on Apple silicon with Python 3.13 and uv. Allow about 175 GB for both sets of weights plus extra space for caches. Keep the generated files outside version control.

```sh
uv venv --python 3.13 .venv
source .venv/bin/activate
uv pip install -r requirements.txt
rev=c93e56b88723044caa5fb44d752795e41f7a0cc8
hf download Qwen/Qwen4-35B-A3B --revision "$rev" --local-dir work/source
hf cache verify Qwen/Qwen4-35B-A3B --revision "$rev" --local-dir work/source --fail-on-missing-files
mkdir -p work/staged
python stage.py "$PWD/work/source"
model=Qwen4-35B-A3B-MLX-8bit
HF_HUB_OFFLINE=1 mlx_vlm.convert --hf-path work/staged --mlx-path "$model" -q --q-bits 8 --q-group-size 64 --q-mode affine
cp work/source/LICENSE work/staged/chat_template.jinja "$model/"
python benchmark.py rerun.csv
```

The [staging script](stage.py) copies Qwen's compatibility tokenizer and chat template and links the original weight files. The benchmark runs offline with remote code disabled. Choose a new CSV filename for each run.
