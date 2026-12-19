# Research

AI agent safety research and local model benchmarks by [Kody Abbott](https://kodyabbott.com). Learning in public.

Each folder is a research project. `notes.md` is the trail, `README.md` is the report.

Research is AI-assisted using Claude Code or OpenAI Codex. I direct and verify, the agent searches and drafts. Project READMEs are marked with an `AI-ASSISTED-NOTE` banner to make this transparent. See [CLAUDE.md](CLAUDE.md) for what that means and how this repo works.

Repo structure based on Simon Willison's [simonw/research](https://github.com/simonw/research). Simon's work on the [Lethal Trifecta](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/) and [prompt injection](https://simonwillison.net/series/prompt-injection/) is a primary source here.

## How it works

The `.claude/` directory contains the agent team that runs this research:
- `agents/` -- specialized agents (researcher, source-verifier, adversarial-reviewer, url-auditor)
- `rules/` -- research workflow and source verification rules, auto-loaded every session
- `settings.json` -- project permissions and model config

See [CLAUDE.md](CLAUDE.md) for full agent instructions.

## Projects

- [Kimi K3.1 Pro on one rented 8x B300 node](kimi-k31-pro-8x-b300/) -- A 1.56 TB open-weight model from launch request to first answer in about 28 minutes on a Lambda node, which providers would actually let a new account start one, two Codex CLI incompatibilities with a small proxy fix, redacted raw outputs, and RFC 3161 timestamps
- [Qwen4-35B-A3B on the M5 Max](qwen4-35b-a3b-m5-max/) -- 8-bit MLX generation at 128, 2,048 and 8,192 input tokens, with raw runs and a reproduction script
- [jensen-gtc-agent-safety](jensen-gtc-agent-safety/) -- Jensen Huang's GTC comments on AI agent capability constraints
- [simon-willison-lenny-podcast](simon-willison-lenny-podcast/) -- Simon Willison on Lenny's Podcast: AI state of the union, lethal trifecta, and agent security
- [local-model-benchmarks](local-model-benchmarks/) -- Same-day benchmarks of trending open models on one known machine, with methodology stated so the numbers can be argued with
- [mac-model-benchmarks](mac-model-benchmarks/) -- M5 Max measurements using native MLX and matched Ollama artifacts, with Windows references, raw results, and rerun commands
- [mac-model-guide-2026-09](mac-model-guide-2026-09/) -- September 2026 local-model recommendations for the M5 Max 128 GB, with category picks, verified artifact sizes, and benchmark priorities
- [deepseek-v4-flash-m5-benchmark](deepseek-v4-flash-m5-benchmark/) -- DeepSeek V4 Flash speed and strict practical-task results on the M5 Max, with temperature/fan telemetry and an expanded model shortlist
- [uncensored-models-m5-benchmark](uncensored-models-m5-benchmark/) -- Five uncensored Hugging Face models (Heretic, abliterated, HauhauCS) ranked on the M5 Max by the 96-case JSON suite, thinking on and off, speed, and Heretic's refusal scorer, with pinned artifacts, raw runs, and the GPT-OSS template fix
- [llamacpp-m5-benchmark](llamacpp-m5-benchmark/) -- The on-disk GGUFs in llama.cpp 0.7.0 on the M5 Max: 9 of 10 load, llama-bench prefill/generation for each, the three Qwen models against earlier Ollama runs of the same files, and why Ollama's gpt-oss:20b does not load
- [qwen-bf16-mlx-vs-llamacpp](qwen-bf16-mlx-vs-llamacpp/) -- Official Qwen3-Coder-30B-A3B and Qwen3.8-27B BF16 weights in MLX 0.32 vs llama.cpp 0.8.0 on the M5 Max: llama.cpp generates 3-9% faster, MLX prefills long prompts 1.3-1.5x faster, BF16 vs Ollama quants, Ollama's 27B Q8_0 shown tensor-identical to a plain Q8_0 of Qwen's weights, and the 0.7.0 -> 0.8.0 re-run
- [stock-qwen-m5-benchmark](stock-qwen-m5-benchmark/) -- Stock Qwen3.8-27B Q8_0 and Qwen3.8-Flash-Next 3-bit on the M5 Max: both 24/24 with thinking on, Flash-Next about 2.6x faster; 23/24 byte-identical answers vs the Windows BF16 run, stock vs Heretic comparison, sharded-GGUF import workaround, raw runs
- [anthropic-only-company-x-thread](anthropic-only-company-x-thread/) -- The Aug 2026 Baker/Douglas/Amodei X exchange on Anthropic, regulation, and open weights: curated full-text report of the public figures, IDs-only dataset (X Developer Policy), and collection cost analysis (X API vs browser automation)
