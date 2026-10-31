# Session URLs -- citation audit

Audited 2026-10-31 by the url-auditor agent. Source: session `8f85fbab-2db1-450c-ac07-c1355f9e2b9c` main JSONL plus 4 subagent JSONLs under `/Users/<user>/.claude/projects/-Users-<user>-repos/8f85fbab-.../subagents/` (two adversarial reviews, one source-verifier, one follow-up review; this auditor's own transcript was excluded and adds no URLs). This session produced two projects: [../llamacpp-m5-benchmark](../llamacpp-m5-benchmark/) (published) and this folder.

Method: regex extraction of `http(s)://` strings from every message block (tool inputs, tool results, text), tagged by where each URL appeared. 102 distinct raw strings. Compared against every `*.md` file in both project folders (README.md, notes.md, review-findings.md).

How each URL entered the session:

- **fetched** -- the session queried it with `curl` (Bash) and used the response.
- **read-from-repo** -- it appeared only inside output of reading other files in this repo (mainly `../stock-qwen-m5-benchmark/` and `../mac-model-benchmarks/`), where it is already cited. Not opened in this session.
- **boilerplate** -- it appeared only inside a fetched response body (release-note templates, requirements files, license text). Not opened.
- **infrastructure** -- system prompt, CLAUDE.md, tool schemas, local hosts. Filtered.

## Cited in the two project folders

| URL | Cited in |
|---|---|
| https://github.com/kodyabbott/research | both READMEs (AI-ASSISTED-NOTE banner) |
| https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next/tree/main | qwen-bf16-mlx-vs-llamacpp/notes.md:46 (fetched; Flash-Next 360.0 GB figure) |

Everything else below is uncited by URL.

## All session URLs by domain

### huggingface.co

Fetched (HF Hub API):

- https://huggingface.co/api/models?author=Qwen&search=Qwen3-Coder-30B&limit=50 (template `search=$q`, also run for `Qwen3.8-27B`, `Qwen3.8-Flash-Next`)
- https://huggingface.co/api/models?author=Qwen&search=GGUF&limit=100
- https://huggingface.co/api/models/Qwen/Qwen3-Coder-30B-A3B-Instruct?blobs=true (template `$r?blobs=true`, also `Qwen3.8-27B`, `Qwen3.8-Flash-Next`)
- https://huggingface.co/api/models/Qwen/Qwen3-Coder-30B-A3B-Instruct (template `$r`, also `Qwen3.8-27B`)
- https://huggingface.co/api/models/Qwen/Qwen3-Coder-30B-A3B-Instruct/revision/b2cff646eb4bb1d68355c01b18ae02e7cf42d120?blobs=true (template `$n/revision/$sha?blobs=true`, also `Qwen3.8-27B` @ `1d4bf0f2...`)
- https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next
- https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next?expand[]=safetensors&expand[]=sha
- https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next/tree/main (cited)

Read-from-repo:

- https://huggingface.co/Qwen/Qwen3.8-Flash-Next
- https://huggingface.co/mlx-community/Qwen3-Coder-30B-A3B-Instruct-4bit/tree/6e302ea604ad9ab206367e2c501d1571023e7b6d
- https://huggingface.co/mlx-community/gpt-oss-20b-MXFP4-Q8/tree/773a7da77e569019bb0fd17a554b263738d669a3
- https://huggingface.co/unsloth/gemma-4-31B-it-GGUF/tree/c1ac76e99d5513b141e8adde7288b85c3f9c32ec
- https://huggingface.co/unsloth/gemma-4-31B-it-GGUF/resolve/c1ac76e99d5513b141e8adde7288b85c3f9c32ec/gemma-4-31B-it-Q8_0.gguf

### api.github.com

Fetched:

- https://api.github.com/repos/ggml-org/llama.cpp/releases/latest
- https://api.github.com/repos/ggml-org/llama.cpp/releases/tags/v0.8.0
- https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=5
- https://api.github.com/repos/ollama/ollama/releases/latest

### formulae.brew.sh

Fetched:

- https://formulae.brew.sh/api/formula/llama.cpp.json
- https://formulae.brew.sh/api/formula/ggml.json (template `$f.json`)

### pypi.org

Fetched:

- https://pypi.org/pypi/mlx/json, https://pypi.org/pypi/mlx-lm/json, https://pypi.org/pypi/torch/json (template `$p/json`)

### github.com

Fetched (git clone):

- https://github.com/ggml-org/llama.cpp.git (cloned at tag `v0.8.0`)

Boilerplate (llama.cpp release bodies b12015-b12020 from the releases API):

- https://github.com/ggml-org/llama.cpp/pull/23780 ("KleidiAI enabled [DISABLED]" link in each release body)
- https://github.com/ggml-org/llama.cpp/attestations/61831888
- https://github.com/ggml-org/llama.cpp/attestations/61919870
- https://github.com/ggml-org/llama.cpp/attestations/62012681
- https://github.com/ggml-org/llama.cpp/attestations/62045373
- https://github.com/ggml-org/llama.cpp/attestations/62071228
- 43 release-asset download links of the form `https://github.com/ggml-org/llama.cpp/releases/download/b120NN/llama-b120NN-bin-{macos-arm64,macos-x64,ubuntu-x64,ubuntu-arm64,ubuntu-s390x,ubuntu-26.04-s390x,ubuntu-zdnn-s390x,ubuntu-vulkan-x64}.tar.gz` and `llama-b120NN-xcframework.zip`, for NN = 15, 17, 18, 19, 20. Two of these were truncated by output limits (`...-ubuntu-vul`, `...-ubuntu-vulkan`), plus one truncated `https://github.com/ggml-org/llama.cpp/releas`.

Read-from-repo:

- https://github.com/ml-explore/mlx-lm
- https://github.com/ollama/ollama/releases/tag/v0.35.0
- https://github.com/ollama/ollama/issues/5245
- https://github.com/kodyabbott/research/tree/main/llamacpp-m5-benchmark (assistant text: link to the published project)
- https://github.com/kodyabbott/research.git (git push output)

### llama.app

- https://llama.app (boilerplate, "Website" line in llama.cpp release bodies)

### download.pytorch.org

- https://download.pytorch.org/whl/cpu (boilerplate, `--extra-index-url` in llama.cpp `requirements-convert_hf_to_gguf.txt`; that file was frozen into `requirements-convert.txt`)

### www.apache.org

- http://www.apache.org/licenses/, http://www.apache.org/licenses/LICENSE-2.0 (boilerplate, license file text)

### Web sources from earlier projects (read-from-repo, adversarial-review subagent of llamacpp-m5-benchmark)

- https://qwen.ai/blog?id=qwen3.8-flash-next
- https://unsloth.ai/docs/models/qwen3.8-next
- https://www.orcarouter.ai/blog/qwen-4-max-lineup-announced-apsara-2026
- https://www.yottalabs.ai/post/qwen-4-release-date-what-is-known-how-to-prepare-2026

All four came from reading `../stock-qwen-m5-benchmark/notes.md` and are cited there.

### Infrastructure (filtered, not audited)

- CLAUDE.md / system-prompt references: github.com/simonw/research, github.com/simonw/research/blob/main/AGENTS.md, simonwillison.net/2025/Nov/6/async-code-research/, platform.claude.com reduce-hallucinations doc, code.claude.com best-practices / memory / claude-code-on-the-web docs, an employer website from the user's global context.
- Schemas and local hosts: json-schema.org (2 schema IDs), www.w3.org/2000/svg, localhost, localhost:8443, app.localhost:3000, 127.0.0.1:11436.
- A git credential-helper config key (`credential.https://github.com.helper`); value not recorded.

## Uncited URLs

Every URL below appears in the session and in neither project's markdown. Judgment on whether each one backs a claim:

### Used as a source for a claim -- cited by description, not by URL

| URL | Claim it backs | Where the claim is |
|---|---|---|
| https://huggingface.co/api/models?author=Qwen&search=GGUF&limit=100 (and the per-model `search=` queries) | "Qwen publishes no GGUF for Qwen3-Coder-30B-A3B or Qwen3.8" | qwen-bf16 notes.md:7 ("HF API search of `author=Qwen`, 2026-10-31") |
| https://huggingface.co/api/models/Qwen/{Qwen3-Coder-30B-A3B-Instruct,Qwen3.8-27B} and `?blobs=true` | Pinned revisions `b2cff646...` / `1d4bf0f2...`, `model_type`, 61.1 GB / 55.6 GB safetensors size, Apache-2.0 license | qwen-bf16 README.md:16, notes.md:25-28 ("per API", "HF `cardData.license`") |
| https://huggingface.co/api/models/Qwen/{repo}/revision/{sha}?blobs=true | Every LFS file matches HF's published SHA-256, 0 mismatches | qwen-bf16 README.md:21, notes.md:34 ("SHA-256 values from the HF API") |
| https://huggingface.co/api/models/Qwen/Qwen3.8-Flash-Next?expand[]=safetensors&expand[]=sha | Flash-Next revision `de4b8e4d...` | qwen-bf16 README.md:133, notes.md:46 (mentions `?expand[]=sha` but not the full URL) |
| https://formulae.brew.sh/api/formula/llama.cpp.json | Homebrew llama.cpp 0.8.0 builds revision `8642541b...`, same as the cloned `v0.8.0` tag | qwen-bf16 notes.md:16 ("formulae.brew.sh API `urls.stable.revision`") |
| https://pypi.org/pypi/mlx/json, https://pypi.org/pypi/mlx-lm/json | mlx 0.32.4 / mlx-lm 0.32.2 were "latest on PyPI 2026-10-31" | qwen-bf16 notes.md:17 |
| https://github.com/ggml-org/llama.cpp.git (tag v0.8.0) | Converter source, HEAD `8642541b...` | qwen-bf16 notes.md:16, README.md:23, 160 (as a `git clone` command, not a link) |

Recommendation: add the exact URLs (or a "Sources" list) for these rows. The claims are traceable from the text, but a reader cannot click through, and the API queries are point-in-time (2026-10-31) results.

### Fetched but no claim depends on it

- https://formulae.brew.sh/api/formula/ggml.json -- ggml 0.28.0 appears in notes.md:15, but that figure is sourced to the local `brew-upgrade.log`, not this fetch.
- https://api.github.com/repos/ggml-org/llama.cpp/releases/latest, .../releases/tags/v0.8.0, .../releases?per_page=5 -- used to check upstream versions and the tag commit before upgrading; the report's version claims rest on `llama-bench --version` and the brew formula. The b12015-b12020 nightly builds are not mentioned.
- https://api.github.com/repos/ollama/ollama/releases/latest -- returned Ollama v0.40.13; Ollama's current version appears in no claim in either project.
- https://pypi.org/pypi/torch/json -- returned torch 2.15.0; the venv pins torch 2.11.0 from llama.cpp's requirements file instead, so this fetch backs nothing.

### Not used as a source (seen only in other files' contents)

- Release-note boilerplate: github.com/ggml-org/llama.cpp/pull/23780, the 5 attestation URLs, the 43 release-asset URLs, https://llama.app.
- https://download.pytorch.org/whl/cpu, apache.org license URLs -- text inside fetched or read files.
- Read-from-repo links already cited in their own projects: https://huggingface.co/Qwen/Qwen3.8-Flash-Next, the mlx-community and unsloth gemma HF links, https://github.com/ml-explore/mlx-lm, https://github.com/ollama/ollama/releases/tag/v0.35.0, https://github.com/ollama/ollama/issues/5245, qwen.ai, unsloth.ai, orcarouter.ai, yottalabs.ai.
- https://github.com/kodyabbott/research/tree/main/llamacpp-m5-benchmark, https://github.com/kodyabbott/research.git -- self-references.

**Note on llamacpp-m5-benchmark:** the session fetched no external URL for that project. Its claims cite local run files and sibling projects by relative path (for example `../stock-qwen-m5-benchmark/README.md#L35`), so it has no uncited fetched sources.
