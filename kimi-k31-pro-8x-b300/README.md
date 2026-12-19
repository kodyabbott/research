# Kimi K3.1 Pro on one rented 8x B300 node

<!-- AI-ASSISTED-NOTE -->
> [!NOTE]
> This is an AI-assisted research report. Research was conducted collaboratively using Claude Code (Anthropic, Claude Mythos 5.2). For more information, see the [main research repository](https://github.com/kodyabbott/research).
<!-- /AI-ASSISTED-NOTE -->

**Date:** December 19, 2026. All times are UTC.

I wanted to know what it takes to run the largest open-weight model I could find on rented hardware: where a node can actually be had, how long it takes from nothing to a first answer, and what breaks when ordinary tools are pointed at it. This is one session, one node, one short prompt. It is a smoke test, not a benchmark.

## Result

`moonshotai/Kimi-K3.1-Pro` (1.56 TB on disk) ran on a single Lambda `gpu_8x_b300_e` node at $76.00/hr.

| Step | Measured |
|---|---|
| Launch request to instance active | 07:24:25 to 07:30:37, about 6 minutes |
| Download, 112 files, unauthenticated | 8 minutes 39 seconds |
| Server start to "Application startup complete" | 07:41:16 to 07:51:15, about 10 minutes |
| GPU memory held by the server during load | 1,925 GiB of 2,149 GiB across 8 GPUs (see caveat below) |
| Short prompt, `reasoning_effort: low`, run twice | 101.8 and 101.6 output tok/s |
| Launch request to first timed answer | about 28 minutes |
| Node lifetime and estimated cost | 81.7 minutes, about $103.50 before tax |

Sources for each row are in [notes.md](notes.md), sections 3 to 7.

**Caveat on the memory row.** Every GPU showed about 246,314 of 275,040 MiB in use, a ratio of 0.896, sampled 87 seconds before the server reported ready. vLLM reserves a fixed fraction of each GPU up front, and I believe its default is 0.9, though I did not confirm that for this image. So 1,925 GiB is most likely the server's reservation, weights plus cache, and not the model's footprint. The recipe page's own figure for the weights in memory is 1,874 GB. The cost is my arithmetic from Lambda's `first_healthy` timestamp and hourly price. Lambda's API has no billing endpoint, so it is not a billed amount.

## What I ran

- **Weights:** commit `c51ef0766d2cef8b78c972f97710245f9866c939`, pulled with the `hf` CLI. Command in [evidence/14](evidence/14-node-download-start.txt).
- **Server:** `vllm/vllm-openai:kimi-k31` at digest `sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99`, with the flags from the [vLLM recipe for B300](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300): tensor parallel 8, `fastsafetensors`, `--max-num-seqs 128`, FlashInfer autotune off. Full command in [evidence/16](evidence/16-node-server-start.txt).
- **Two changes to the recipe:** I bound the port to `127.0.0.1` and reached it over an SSH tunnel, and I set `HF_HUB_OFFLINE=1` so the server could only use the pinned local files.
- **Hardware as reported by the node:** eight "NVIDIA B300 SXM6 AC" at 275,040 MiB each. [evidence/13](evidence/13-node-preflight-gpus-disk.txt)

The recipe command also uses `--privileged`, `--ipc=host`, and `--trust-remote-code`. I ran it as published. I have not reviewed what those settings expose, and that is the obvious follow-up.

## Finding a node was the hard part

Three providers listed the same class of machine. Only one would let me start it that night. My Lambda and Civo accounts were created that day; the AWS account is older but had never run GPU instances.

| Provider | Listed | Could I launch it? |
|---|---|---|
| Lambda | 8x B300, $76.00/hr, capacity in one region | Yes |
| AWS | `p6-b300.48xlarge`, $142.416/hr on demand, about $55 to $69/hr spot | No. On-demand and spot quotas for the P family were both 0. |
| Civo | 8x B300, $59.92/hr list, London only | No. The account quota was 16 cores and 64 GB of RAM; the node needs 80 cores and 1,876 GB. |

Details worth keeping:

- **AWS's only open route was a prepaid block.** The same account that had zero on-demand and zero spot quota had a Capacity Block quota of 6,144 vCPUs, and a 24-hour block was on offer for $3,100.03. [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
- **Capacity and permission did not line up.** I filed spot quota requests in six regions. The one AWS approved within the hour, us-east-1, had a spot placement score of 1 out of 10. Regions scoring 9 were still pending. [evidence/29](evidence/29-aws-quota-approved-civo-unchanged.txt), [evidence/30](evidence/30-aws-spot-placement-scores-later.txt)
- **AWS lists a Rubin instance type** (`p7-rubin.48xlarge`, us-west-2) with no published price. [evidence/02](evidence/02-aws-gpu-instance-types.txt), [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
- **Lambda's stock was thin.** The B300 type had capacity in one region, and every 8x B200 and 8x H100 type showed none. [evidence/09](evidence/09-lambda-instance-types-and-capacity.txt)

Civo's price is its list price, read from its pricing page; I could not confirm it by launching. I also read list prices for Latitude.sh ($64/hr) and Hyperstack ($10.00 per GPU-hour) and checked availability at neither. Nothing was launched on AWS or Civo.

## Pointing ordinary clients at it

- **Open WebUI** reached the model unchanged over the tunnel. I am inferring that from the server logging successful chat-completions calls while it was in use; I did not save a chat transcript. [evidence/24](evidence/24-server-request-counts.txt)
- **Codex CLI** failed twice against the server's responses endpoint, for separate reasons. Codex was 0.155.1 for the first failure and had updated itself to 0.179.0 by the second. [evidence/36](evidence/36-codex-versions-in-session-records.txt)
  1. My Codex config sets reasoning effort `medium`, which this model does not accept. That is a setting of mine, not necessarily Codex's default. The server answered: "Unsupported thinking_effort='medium'; supported values are ['high', 'low', 'max']." [evidence/22](evidence/22-codex-thinking-effort-error.txt)
  2. With effort set to `high`, the server answered: "Unknown message role 'developer' at index 0." [evidence/23](evidence/23-codex-developer-role-error.txt)
- **Fix:** a 53-line local proxy that renames the `developer` role to `system` and forwards everything else: [node-files/kimi_proxy.py](node-files/kimi_proxy.py). Through it, Codex got an answer, and the proxy log shows 54 successful responses calls. [evidence/25](evidence/25-proxy-codex-test.txt), [node-files/proxy.log](node-files/proxy.log)

## What this does not show

- **Throughput under load.** One client, one short prompt, low reasoning effort.
- **Answer quality.** I did not evaluate the model.
- **Codex tool use end to end.** The model issued a shell tool call; my non-interactive run had no approver, so Codex rejected it. [evidence/26](evidence/26-proxy-codex-tool-call-test.txt)
- **The billed cost.** See above.
- **Repeatability.** One run. Download speed and boot time will vary.

## Verifying this report

- [SHA256SUMS](SHA256SUMS) lists a SHA-256 for every file in this folder. Any later edit changes a hash.
- [PRIVATE-COMMITMENTS.txt](PRIVATE-COMMITMENTS.txt) lists a salted SHA-256 for the unredacted version of each evidence file, which I hold privately. I can reveal any one of them later, with its salt, and it can be checked against this list without exposing the others. The full session transcripts stay private and are not committed to here.
- [timestamps/](timestamps/) holds RFC 3161 timestamp tokens from independent timestamp authorities over a manifest of those hashes and the Git commit. See [timestamps/README.md](timestamps/README.md) for how to check them.

A timestamp proves these exact bytes existed by the stated time. It does not prove the events happened. Independent corroboration exists outside this repo: the Lambda invoice and the AWS support cases for the quota requests.

## Files

- [notes.md](notes.md) -- running log, with every claim linked to raw output and a list of what I got wrong
- [evidence/](evidence/) -- 37 captured command outputs, identifiers redacted
- [node-files/](node-files/) -- the proxy, its log, the image pull log, and one raw model response
- [session-urls.md](session-urls.md) -- external URLs this report relies on
