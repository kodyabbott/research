# Run notes -- December 19, 2026 (all times UTC)

Running log of one session: finding a rentable node for Kimi K3.1 Pro, loading it, connecting two clients, and shutting it down. Each numbered item links the raw output it rests on. In the evidence files, account IDs, IPs, instance and key IDs, local paths and session IDs are redacted as `<...>`. The "Call issued" time in each evidence header is when the command was sent, not when its output finished.

Statements marked **(my account)** are things I know happened but have no published evidence file for.

## 1. Model and sizing

1. `moonshotai/Kimi-K3.1-Pro` at commit `c51ef0766d2cef8b78c972f97710245f9866c939`: 112 files, 1,561.4 GB summed from the Hub API (`https://huggingface.co/api/models/<repo>?blobs=true`). Nine repos were sized the same way; `Qwen/Qwen3.8-2.4T-A95B-FP8` is larger on disk at 2,496.2 GB. [evidence/01](evidence/01-hub-repo-sizes-and-commits.txt)
2. The vLLM recipe page gives a single-node command for B300 with tensor parallel 8 and the MXFP4 variant, and lists 1,874 GB for that variant. Source: [recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300), read 2026-12-19 06:54. The page was read in a browser and no capture is saved. During review, the source-verifier found the figure in the page data as `vram_minimum_gb: 1874`; the adversarial-reviewer's fetch did not find it in the rendered text.
3. **TODO (unverified):** I did not confirm the 1,874 GB figure independently. README carries this as "the recipe page lists a minimum of".

## 2. Where a node was available

1. **Lambda.** The API listed `gpu_8x_b300_e` (8x B300, 288 GB) at $76.00/hr with capacity in `us-west-5` only. The capture shows the twelve most expensive types; among them every 8x B200 and 8x H100 entry showed no capacity. [evidence/09](evidence/09-lambda-instance-types-and-capacity.txt)
2. **AWS.** `p6-b300.48xlarge` exists in us-east-1 and us-west-2; `p7-rubin.48xlarge` exists in us-west-2. [evidence/02](evidence/02-aws-gpu-instance-types.txt)
   - On-demand list price $142.416/hr; no price is published for the Rubin type. [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
   - Spot history: $54.79 to $55.35/hr in us-west-2, $62.06 to $68.68/hr in us-east-1. [evidence/03](evidence/03-aws-zones-quotas-spot-history.txt)
   - Account quotas at 06:58: "Running On-Demand P instances" 0.0 and "All P Spot Instance Requests" 0.0, while "Concurrent P6-B300 Capacity Blocks per account" was 6144.0. The output gives no unit for the last figure. [evidence/03](evidence/03-aws-zones-quotas-spot-history.txt), [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
   - A 24-hour Capacity Block was offered at $3,100.03 upfront, earliest start 2026-12-20 11:30 in us-west-2a and 2026-12-22 11:30 in us-east-1b. [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
   - Spot placement score for one instance, first check: 9 and 4 in us-west-2 zones, 1 in us-east-1. [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt) Later check across six regions: [evidence/30](evidence/30-aws-spot-placement-scores-later.txt).
   - Six regions enabled on the account offered the type. The first scan was backgrounded after five; the complete output is in [evidence/39](evidence/39-aws-regions-offering-p6-b300-complete.txt). I filed one spot quota request per region, 192 each. [evidence/06](evidence/06-aws-spot-quota-requests-filed.txt)
   - Timing of the us-east-1 request: filed about 07:09 (from the open cases' last-updated times), case closed 07:23:33, quota still 0.0 at 07:27:10, quota 192.0 at 08:37:46. Nothing between those last two readings. [evidence/34](evidence/34-aws-quota-watch.txt), [evidence/29](evidence/29-aws-quota-approved-civo-unchanged.txt)
   - Nothing was launched on AWS, and I requested no on-demand quota increase.
3. **Civo.** The CLI listed `an.g1.b300sxm.x8` (8x B300, 80 cores, `ram_mb` 1875968, 1,000 GB disk) in `lon1`. I queried `nyc1`, `lon1` and `fra1`; the account also lists `jkt1` and `mum1`, which I did not query. Account quota: 16 cores, 64512 MB RAM, 400 GB disk. Civo's pricing page shows the same size as "1832 GB" of RAM, so the CLI's MB are 1024-based. [evidence/07](evidence/07-civo-account-quota.txt), [evidence/08](evidence/08-civo-gpu-sizes.txt) No quota increase was requested from Civo.
4. **List prices read from provider pages on 2026-12-19, no raw capture saved:** Civo 8x B300 $59.92/hr, shown under London prices ([civo.com/pricing](https://www.civo.com/pricing)); Latitude.sh 8x HGX B300 "Starting At $64/hr" ([latitude.sh/pricing](https://www.latitude.sh/pricing)); Hyperstack B300 $10.00 per GPU-hour on demand ([hyperstack.cloud/gpu-pricing](https://www.hyperstack.cloud/gpu-pricing)). The source-verifier re-fetched all three during review and found each figure still present. Availability was not checked on Latitude.sh or Hyperstack.
5. Third-party price trackers and benchmark roundups came up in searches during the session and disagreed with each other. None was opened as a source and none of their figures is used. See [session-urls.md](session-urls.md).
6. **(my account)** The Lambda and Civo accounts were created on the day of the session. The AWS account is older and had not run GPU instances.

## 3. Launch on Lambda

1. Launch request sent 07:24:25. [evidence/11](evidence/11-lambda-launch-request.txt)
2. Polled every 20 seconds: `booting` until `active` at 07:30:37. [evidence/12](evidence/12-lambda-boot-polling.txt)
3. Lambda's own `first_healthy` timestamp: 07:30:13.010563. [evidence/28](evidence/28-lambda-first-healthy.txt)
4. Preflight: eight "NVIDIA B300 SXM6 AC" GPUs at 275,040 MiB each, 11T free on `/`, Ubuntu 24.04.5, Docker 29.9.2. Docker needed `sudo`. [evidence/13](evidence/13-node-preflight-gpus-disk.txt)
5. The SSH key was created for this node with no passphrase, and connections used `StrictHostKeyChecking=accept-new`. **(my account)** I deleted the key from Lambda and from the laptop after shutdown.

## 4. Download and load

1. Download with the `hf` CLI in a venv, unauthenticated, `HF_XET_HIGH_PERFORMANCE=1`, `--max-workers 16`, pinned to the commit above. The CLI was installed unpinned and its version was not recorded. Exact command: [evidence/14](evidence/14-node-download-start.txt).
2. 77G on disk after the first 45 seconds. [evidence/14](evidence/14-node-download-start.txt)
3. Progress samples every 30 seconds, 106 GiB at 07:32:26 to 1,455 GiB at 07:40:28. [evidence/32](evidence/32-node-download-progress.txt)
4. The CLI reported "Fetching 112 files: 100%" with an elapsed time of 08:39. [node-files/download.log.tail.txt](node-files/download.log.tail.txt)
5. Image `vllm/vllm-openai:kimi-k31`, digest `sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99`. [node-files/pull.log](node-files/pull.log) The server's `system_fingerprint` was `vllm-0.1.dev24216+g266e88c05-tp8-000f075a`. [node-files/resp.json](node-files/resp.json)
6. Server started 07:41:16 with the recipe's B300 flags. Differences from the recipe: `-p 127.0.0.1:8000:8000` instead of `-p 8000:8000`, `HF_HUB_OFFLINE=1`, `--revision`, `sudo`, and `-d --name kimi`. Exact command: [evidence/16](evidence/16-node-server-start.txt).
7. At 07:49:48, GPU memory in use was 246,314 to 246,636 MiB per GPU, 1,925 GiB of 2,149 GiB in total, 0.896 of each GPU. The log at that moment shows kernel warm-up. [evidence/17](evidence/17-node-gpu-memory-during-load.txt)
   - **Correction made in review:** I first wrote that vLLM's default memory fraction is 0.9 and that this figure was therefore the server's reservation. vLLM's docs say the default for `--gpu-memory-utilization` is "1.0 with the extensible KV cache (sized from measured memory) and 0.92 otherwise" ([docs.vllm.ai engine args](https://docs.vllm.ai/en/latest/configuration/engine_args.html), fetched by the source-verifier 2026-12-19). Neither matches 0.896, and this image is a dev build. I removed the inference. **TODO (unverified):** what the figure consists of, and whether it changed after startup.
8. The log shows "Application startup complete." immediately after route lines stamped 07:51:15; the line itself has no timestamp. [evidence/18](evidence/18-node-server-ready.txt)
9. My readiness watcher's memory column was broken (`bc` was not installed), so it shows `gpu_mem_used_total=MiB` with no number. [evidence/33](evidence/33-node-server-readiness-watch.txt)
10. `/v1/models` reported `max_model_len: 1048576`. [evidence/35](evidence/35-node-models-endpoint.txt)

## 5. Test prompt

1. Request body: `max_tokens: 700`, `reasoning_effort: low`, one user message. It is the heredoc in the command section of [evidence/35](evidence/35-node-models-endpoint.txt). The server's generation config set temperature 1.0. [evidence/16](evidence/16-node-server-start.txt)
2. Sent twice back to back, non-streaming: 6.0 s at 101.8 tok/s, then 4.1 s at 101.6 tok/s. The rate is completion tokens over total wall-clock time, so it includes prompt processing. The first run used 609 completion tokens, 552 of them reasoning; the second run's token count was not printed. [evidence/19](evidence/19-node-test-prompt-two-runs.txt)
3. The saved raw response is from an earlier send of the same request (543 completion tokens). It is not one of the two timed runs. [node-files/resp.json](node-files/resp.json)
4. This is a smoke test: one short prompt, one client, no concurrency, no streaming.

## 6. Clients

1. **Open WebUI** (Docker, on a laptop through an SSH tunnel): a request from inside its container to the tunnel returned the model list. [evidence/40](evidence/40-open-webui-reaches-model.txt) The server logged chat-completions 200s in the following minutes, which could be from any client. [evidence/24](evidence/24-server-request-counts.txt) I did not record a chat through it.
2. **Codex CLI** against `/v1/responses` failed for two separate reasons.
   - Versions: 0.155.1 for the first failure, 0.179.0 for the second, 0.179.0 on the node. I did not record why it changed. [evidence/36](evidence/36-codex-versions-in-session-records.txt), [evidence/37](evidence/37-node-codex-version.txt)
   - First: the session used reasoning effort `medium`. **(my account)** My Codex config sets that. The server logged `AssertionError: Unsupported thinking_effort='medium'; supported values are ['high', 'low', 'max'].` and returned HTTP 500; Codex showed "Reconnecting..." and a high-demand message. [evidence/22](evidence/22-codex-thinking-effort-error.txt), [evidence/20](evidence/20-codex-first-failure.txt)
   - Second, with effort `high`: `Unknown message role 'developer' at index 0.` returned to the client as HTTP 400. [evidence/23](evidence/23-codex-developer-role-error.txt)
   - Also in the same window: ten `POST /v1/responses` 404s that I did not investigate. [evidence/24](evidence/24-server-request-counts.txt)
3. A direct `/v1/responses` call with a plain string input returned 200. [evidence/21](evidence/21-codex-direct-responses-call-and-traceback.txt)
4. Fix: a small proxy on the node that rewrites role `developer` to `system` and forwards everything else. [node-files/kimi_proxy.py](node-files/kimi_proxy.py)
5. Through the proxy, `codex exec` returned "ready" (8,168 tokens used). [evidence/25](evidence/25-proxy-codex-test.txt)
6. Asked to run a shell command, the model issued the tool call; Codex rejected it with "approval request failed" because the run was non-interactive. [evidence/26](evidence/26-proxy-codex-tool-call-test.txt)
7. The proxy log has 54 `POST /v1/responses -> 200` lines with 2 to 4 roles rewritten per request. [node-files/proxy.log](node-files/proxy.log) **(my account)** Most of those are from an interactive Codex session I ran on the node afterward.
8. **TODO (unverified):** I have no record of a Codex tool call completing end to end.

## 7. Shutdown and cost

1. Seven guessed billing paths on Lambda's API returned 404, and the instance record carries `price_cents_per_hour: 7600`. [evidence/27](evidence/27-lambda-api-no-billing-endpoint.txt) The complete OpenAPI path list, 48 paths, has none for billing, usage, invoices, credits or balance. [evidence/38](evidence/38-lambda-openapi-paths-complete.txt)
2. Terminate request sent 08:51:56; account showed 0 instances at 08:53:13. [evidence/31](evidence/31-lambda-terminate.txt)
3. Cost estimates at $76.00/hr, before tax:
   - `first_healthy` 07:30:13 to terminate request 08:51:56: 81.7 minutes, about $103.50.
   - Launch request 07:24:25 to zero instances 08:53:13: 88.8 minutes, about $112.50.
   - I have not sourced Lambda's rule for when billing starts and stops. **TODO:** replace with the invoice figure.

## Things I got wrong during the session

- **(my account)** Estimated three hours and about $228 for the test before running it. It took under 90 minutes.
- **(my account)** Guessed the model would need two 8x B200 nodes before reading the recipe, which says one 8x B300 node.
- Read a closed AWS case with quota still 0 as a decline. The quota read 192 at the next check, 70 minutes later.
- Wrote a test script beforehand ([node-files/original-untested-script.sh](node-files/original-untested-script.sh)) that called Docker without `sudo` and installed with a bare `pip`. Only its preflight stage ran. I did the download in a venv and started the server by hand, and never tested whether the script's own download stage works.

## Review pass

The repo's three review agents ran against commit `53e941c`. What changed as a result:

- **Evidence files regenerated.** A redaction pattern had replaced the 40-character model commit with `<aws-request-id>` in two files, and local paths and session IDs were left in several others. Four captures were added (35 with the request body, 38, 39, 40).
- **Claims narrowed** to what the evidence shows: the "largest model" wording, the provider table (no launch was attempted on AWS or Civo), the AWS approval timing, Civo's regions and RAM units, the Lambda billing-endpoint claim, the cost row, and the Codex section.
- **One inference removed:** the vLLM memory-fraction reasoning in 4.7.
- **Verification docs corrected:** what `SHA256SUMS` covers, which evidence files have private commitments, and the OpenSSL commands.
- **session-urls.md** replaced with the url-auditor's privacy-filtered findings.

Not acted on: the banner's model name differs from the repo template's example and is left for me to confirm; and timezone offsets remain in a few AWS timestamps.
