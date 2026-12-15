# Run notes • December 14, 2026

1. Downloaded [Qwen's BF16 release](https://huggingface.co/Qwen/Qwen4-35B-A3B/tree/c93e56b88723044caa5fb44d752795e41f7a0cc8). The HF CLI verified 55 files. The default processor requested remote code. [stage.py](stage.py) uses Qwen's tokenizer-compat files and the built-in Qwen4Processor instead. Run it in a fresh directory with an absolute source path.
2. Converted with MLX-VLM. [Conversion excerpt](conversion.txt) records the tensor check and converter output. [Local file hashes](weights.csv) identify the measured build. The optional MTP predictor is absent. Text and image smoke tests preceded this text benchmark.
3. Loaded once. [Console output](run.txt) includes device details, timings and short generated excerpts. [CSV](benchmark.csv) starts with a warm-up, then three ordered passes, then one longer response. The quoted excerpts are partial by design.
4. macOS power checks during the session showed battery at launch and AC later, with the battery still discharging. No per-run power or temperature telemetry. No other model or runtime was timed in this test.
