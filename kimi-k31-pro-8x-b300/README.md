# Kimi K3.1 Pro on one rented 8x B300 node

<!-- AI-ASSISTED-NOTE -->
> [!NOTE]
> This is an AI-assisted research report. Research was conducted collaboratively using Claude Code (Anthropic, Claude Mythos 5.2). For more information, see the [main research repository](https://github.com/kodyabbott/research).
<!-- /AI-ASSISTED-NOTE -->

**Date:** December 19, 2026. All times are UTC. All prices are as read on that date.

I wanted to know what it takes to run one of the largest open-weight models on rented hardware: where a node can actually be had, how long it takes from nothing to a first answer, and what breaks when ordinary tools are pointed at it. Kimi K3.1 Pro is 2.8T parameters by its [model card](https://huggingface.co/moonshotai/Kimi-K3.1-Pro). Of the nine repos I sized, one, Qwen3.8-2.4T, is larger on disk. [evidence/01](evidence/01-hub-repo-sizes-and-commits.txt)

This is one session, one node, one short prompt. It is a smoke test, not a benchmark.

## Result

`moonshotai/Kimi-K3.1-Pro` (1,561.4 GB on disk) ran on a single Lambda `gpu_8x_b300_e` node at $76.00/hr.

| Step | Measured |
|---|---|
| Launch request to instance active | 07:24:25 to 07:30:37, about 6 minutes |
| Download, 112 files, unauthenticated | 8 minutes 39 seconds |
| Server start to "Application startup complete" | 07:41:16 to 07:51:15, about 10 minutes |
| GPU memory in use during load, at 07:49:48 | 1,925 GiB of 2,149 GiB across 8 GPUs |
| Short prompt, run twice, non-streaming | 101.8 and 101.6 completion tokens per second of wall-clock time |
| Launch request to first timed answer | about 28 minutes |
| Lambda's `first_healthy` to my terminate request | 81.7 minutes, about $103.50 at the hourly rate |

Sources for each row are in [notes.md](notes.md), sections 3 to 7.

**How to read three of those rows.**

- **Memory.** The sample was taken during kernel warm-up, 87 seconds before the server reported ready. I do not know how it splits between weights and cache, or whether it grew afterward. The recipe page lists a minimum of 1,874 GB of GPU memory for this variant, which is about 1,745 GiB.
- **Speed.** The figure is completion tokens divided by total request time, so it includes prompt processing and the wait for the first token. The request used `reasoning_effort: low` and `max_tokens: 700`, and in the first run 552 of 609 completion tokens were reasoning tokens. Sampling temperature was 1.0, so length varies between runs. [evidence/35](evidence/35-node-models-endpoint.txt), [evidence/19](evidence/19-node-test-prompt-two-runs.txt)
- **Cost.** This is arithmetic, not a billed amount. Lambda's API has no billing endpoint, and I have not sourced the rule for when its billing starts and stops. Measured from launch request to the account showing zero instances, the span is 88.8 minutes, about $112.50. **TODO:** replace with the invoice figure.

## What I ran

- **Weights:** commit `c51ef0766d2cef8b78c972f97710245f9866c939`, pulled with the `hf` CLI (version not recorded, installed unpinned). Command in [evidence/14](evidence/14-node-download-start.txt).
- **Server:** `vllm/vllm-openai:kimi-k31` at digest `sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99`. The server identified its build as `vllm-0.1.dev24216+g266e88c05`. [node-files/pull.log](node-files/pull.log), [node-files/resp.json](node-files/resp.json)
- **Flags:** those of the [vLLM recipe for B300](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300): tensor parallel 8, `fastsafetensors`, `--max-num-seqs 128`, FlashInfer autotune off. The weights are MXFP4 for the routed experts with the rest in BF16, per that page. Full command in [evidence/16](evidence/16-node-server-start.txt).
- **Changes from the recipe:** I bound the port to `127.0.0.1` instead of all interfaces, set `HF_HUB_OFFLINE=1`, pinned `--revision`, ran Docker with `sudo`, and ran the container detached under a name.
- **Hardware as reported by the node:** eight "NVIDIA B300 SXM6 AC" at 275,040 MiB each. [evidence/13](evidence/13-node-preflight-gpus-disk.txt)

**Do not copy this setup onto a machine you care about.** `--trust-remote-code` runs Python from the model repository, and it does so as root inside a `--privileged`, `--ipc=host` container, which is effectively root on the host. I ran the recipe as published on a disposable node and have not reviewed that code. The SSH key had no passphrase and host-key checking was set to accept on first use, which is acceptable only for a throwaway machine.

## Finding a node was the hard part

I had accounts with three providers that listed this class of machine. At the time I chose, about 07:20, only one showed a path to starting it that night. I launched on Lambda only. The AWS and Civo rows are read from quotas; I did not attempt a launch on either.

| Provider | Listed (Dec 19, 2026) | Launchable at 07:20, judged from quotas |
|---|---|---|
| Lambda | 8x B300, $76.00/hr, capacity in one region | Yes, and I launched it |
| AWS | `p6-b300.48xlarge`, $142.416/hr on demand, about $55 to $69/hr spot | No. P-family on-demand and spot quotas were both 0 at 06:58. |
| Civo | 8x B300, $59.92/hr list price, London | No. Account quota was 16 cores and 64,512 MB of RAM; the size needs 80 cores and 1,875,968 MB. |

Details worth keeping:

- **AWS's only open route was a prepaid block, and not for that night.** The same account had a quota of 6,144 for "Concurrent P6-B300 Capacity Blocks". A 24-hour block was offered at $3,100.03, with the earliest start on Dec 20 at 11:30. [evidence/03](evidence/03-aws-zones-quotas-spot-history.txt), [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
- **Capacity and permission did not line up.** I filed spot quota requests in six regions at about 07:09. The us-east-1 case closed at 07:23; its quota still read 0 at 07:27 and read 192 when I next checked at 08:37. That region had a spot placement score of 1 out of 10. Four regions scoring 9 were still pending. I never tried a launch there. [evidence/34](evidence/34-aws-quota-watch.txt), [evidence/29](evidence/29-aws-quota-approved-civo-unchanged.txt), [evidence/30](evidence/30-aws-spot-placement-scores-later.txt)
- **AWS lists a Rubin instance type** (`p7-rubin.48xlarge`, us-west-2) with no published price. [evidence/02](evidence/02-aws-gpu-instance-types.txt), [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
- **Lambda's stock was thin.** The B300 type had capacity in one region. Among the twelve most expensive types, every 8x B200 and 8x H100 entry showed none. [evidence/09](evidence/09-lambda-instance-types-and-capacity.txt)
- **Civo.** I queried three of its five regions and found the size in London only; its pricing page was also showing London prices. I did not ask Civo to raise the quota. [evidence/07](evidence/07-civo-account-quota.txt), [evidence/08](evidence/08-civo-gpu-sizes.txt)

My Lambda and Civo accounts were created that day, and the AWS account had never run GPU instances. That is my own account of events; no evidence file shows it.

I also read list prices for Latitude.sh ($64/hr) and Hyperstack ($10.00 per GPU-hour) and checked availability at neither.

## Pointing ordinary clients at it

- **Open WebUI** in Docker reached the model over the tunnel with no changes on the server side. A request from inside its container listed the model, and the server logged successful chat-completions calls while it was in use. I did not save a chat transcript. [evidence/40](evidence/40-open-webui-reaches-model.txt), [evidence/24](evidence/24-server-request-counts.txt)
- **Codex CLI** failed against the server's responses endpoint for two separate reasons. Codex was 0.155.1 for the first and 0.179.0 for the second; I did not record why the version changed. [evidence/36](evidence/36-codex-versions-in-session-records.txt)
  1. The session ran with reasoning effort `medium`, which my Codex config sets (my own account; the config is not published). The server returned HTTP 500 and logged: "AssertionError: Unsupported thinking_effort='medium'; supported values are ['high', 'low', 'max']." Codex itself showed only reconnect errors. [evidence/22](evidence/22-codex-thinking-effort-error.txt), [evidence/20](evidence/20-codex-first-failure.txt)
  2. With effort set to `high`, the server returned HTTP 400: "Unknown message role 'developer' at index 0." [evidence/23](evidence/23-codex-developer-role-error.txt)
- **Unexplained:** the server also logged ten `404` responses on the responses endpoint in the same window. I did not investigate them. [evidence/24](evidence/24-server-request-counts.txt)
- **Fix for the second failure:** a 53-line local proxy that renames the `developer` role to `system` and forwards everything else: [node-files/kimi_proxy.py](node-files/kimi_proxy.py). Through it, Codex got an answer, and the proxy log shows 54 successful responses calls. [evidence/25](evidence/25-proxy-codex-test.txt), [node-files/proxy.log](node-files/proxy.log)

The proxy is a quick fix, not something to deploy. It has no authentication, forwards any path, reads the whole request body into memory, and does not handle an upstream failure. It is only reasonable bound to localhost on a single-user machine.

## What this does not show

- **Throughput under load, time to first token, or streaming.** One client, one short non-streaming prompt of 118 tokens.
- **Long context.** The server reported a 1,048,576-token limit; I tested none of it.
- **High or max reasoning effort.**
- **Answer quality.** I did not evaluate the model.
- **Codex tool use end to end.** The model issued a shell tool call; my non-interactive run had no approver, so Codex rejected it. [evidence/26](evidence/26-proxy-codex-tool-call-test.txt)
- **Integrity of the weights.** I pinned a commit and the CLI reported 112 files downloaded. I did not checksum them.
- **The billed cost.** See above.
- **Repeatability.** One run. Download speed and boot time depend on the node and region.

## Verifying this report

- [SHA256SUMS](SHA256SUMS) lists a SHA-256 for every file in this folder except itself and the `timestamps/` folder. Any later edit to a listed file changes its hash.
- [PRIVATE-COMMITMENTS.txt](PRIVATE-COMMITMENTS.txt) lists a salted SHA-256 for the unredacted version of each evidence file that came from a single command, which I hold privately. I can reveal any one of them later, with its salt, and it can be checked against the list without exposing the others.
- [timestamps/](timestamps/) holds RFC 3161 timestamp tokens from two independent timestamp authorities over manifests naming a Git commit and these checksum files. [timestamps/README.md](timestamps/README.md) explains how to check them and what each manifest covers.

What this does and does not establish:

- **A timestamp proves these exact bytes existed by the stated time.** It does not prove the events happened.
- **The tokens were issued about 8.5 hours after the session ended** (session ended 08:53; first token 17:24). They say nothing about what existed during the session.
- **Corroboration exists, but only I can check it:** the Lambda invoice and the AWS support cases. The identifiers that would let anyone else ask those providers are redacted here.
- **The full session transcripts stay private.** The first-draft manifest did include a digest of an archive of them; see [timestamps/README.md](timestamps/README.md) for why that digest can no longer be opened.

## Review

The repo's source-verifier, url-auditor and adversarial-reviewer agents were run against the first stamped version. Their findings led to the corrections in the Git history after commit `53e941c`. A summary is at the end of [notes.md](notes.md).

## Files

- [notes.md](notes.md) -- running log, with every claim linked to raw output, TODOs, and a list of what I got wrong
- [evidence/](evidence/) -- 40 captured command outputs, identifiers redacted
- [node-files/](node-files/) -- the proxy, its log, the image pull log, one raw model response, and the test script I wrote beforehand, of which only the first stage ran
- [session-urls.md](session-urls.md) -- external URLs, from the url-auditor's pass over the session transcripts
