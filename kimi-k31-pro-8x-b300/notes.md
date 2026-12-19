# Run notes • December 19, 2026 (all times UTC)

Running log of one session: finding a rentable node for Kimi K3.1 Pro, loading it, connecting two clients, and shutting it down. Each numbered item links the raw output it rests on. Identifiers (account IDs, IPs, instance and key IDs) are redacted in every evidence file.

## 1. Model and sizing

1. `moonshotai/Kimi-K3.1-Pro` at commit `c51ef0766d2cef8b78c972f97710245f9866c939`: 112 files, 1,561.4 GB summed from the Hub API. [evidence/01](evidence/01-hub-repo-sizes-and-commits.txt)
2. The vLLM recipe page lists the MXFP4 variant at 1,874 GB of GPU memory and gives a single-node command for "B300 · TP=8 · MXFP4". Source: [recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300), read 2026-12-19. The page text was read in a browser; no raw capture is saved here.
3. **TODO (unverified):** I did not confirm the 1,874 GB figure independently before launch. The measured figure after load is in item 4.5.

## 2. Where a node was available

1. **Lambda.** The API listed `gpu_8x_b300_e` (8x B300, 288 GB) at $76.00/hr with capacity in `us-west-5` only. Every 8x B200 and 8x H100 type showed no capacity. [evidence/09](evidence/09-lambda-instance-types-and-capacity.txt)
2. **AWS.** `p6-b300.48xlarge` exists in us-east-1 and us-west-2; `p7-rubin.48xlarge` exists in us-west-2. [evidence/02](evidence/02-aws-gpu-instance-types.txt)
   - On-demand list price $142.416/hr; no price is published for the Rubin type. [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
   - Spot history: about $55/hr in us-west-2, $62 to $69/hr in us-east-1. [evidence/03](evidence/03-aws-zones-quotas-spot-history.txt)
   - Account quotas: "Running On-Demand P instances" 0 and "All P Spot Instance Requests" 0, while "Concurrent P6-B300 Capacity Blocks per account" was 6,144. [evidence/03](evidence/03-aws-zones-quotas-spot-history.txt), [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
   - A 24-hour Capacity Block was offered at $3,100.03 upfront. [evidence/04](evidence/04-aws-prices-capacity-blocks-placement.txt)
   - Spot placement score for one instance: 9 in us-west-2, 1 in us-east-1 (first check); a later check across six regions is in [evidence/30](evidence/30-aws-spot-placement-scores-later.txt).
   - Six spot quota requests (192 vCPUs each) were filed, one per region offering the type. [evidence/05](evidence/05-aws-regions-offering-p6-b300.txt), [evidence/06](evidence/06-aws-spot-quota-requests-filed.txt)
   - us-east-1 was approved (quota 192) by 08:37; the other five were still open. [evidence/29](evidence/29-aws-quota-approved-civo-unchanged.txt), [evidence/34](evidence/34-aws-quota-watch.txt)
   - Nothing was launched on AWS.
3. **Civo.** The CLI listed `an.g1.b300sxm.x8` (8x B300, 80 cores, 1,875,968 MB RAM, 1,000 GB disk) in `lon1` only. A new account's quota was 16 cores, 64,512 MB RAM, 400 GB disk. [evidence/07](evidence/07-civo-account-quota.txt), [evidence/08](evidence/08-civo-gpu-sizes.txt)
4. **List prices read from provider pages on 2026-12-19, no raw capture saved:** Civo 8x B300 $59.92/hr ([civo.com/pricing](https://www.civo.com/pricing)), Latitude.sh 8x HGX B300 "Starting At $64/hr" ([latitude.sh/pricing](https://www.latitude.sh/pricing)), Hyperstack B300 $10.00 per GPU-hour ([hyperstack.cloud/gpu-pricing](https://www.hyperstack.cloud/gpu-pricing)). Availability was not checked on Latitude.sh or Hyperstack.
5. **TODO (unverified):** third-party price trackers and benchmark roundups consulted during the session disagreed with each other. None of their figures are used in the README.

## 3. Launch on Lambda

1. Launch request sent 07:24:25. [evidence/11](evidence/11-lambda-launch-request.txt)
2. Polled every 20 seconds: `booting` until `active` at 07:30:37. [evidence/12](evidence/12-lambda-boot-polling.txt)
3. Lambda's own `first_healthy` timestamp: 07:30:13.010563. [evidence/28](evidence/28-lambda-first-healthy.txt)
4. Preflight: eight "NVIDIA B300 SXM6 AC" GPUs at 275,040 MiB each, 11T free on `/`, Ubuntu 24.04.5, Docker 29.9.2. Docker needed `sudo`. [evidence/13](evidence/13-node-preflight-gpus-disk.txt)

## 4. Download and load

1. Download with the `hf` CLI in a venv, unauthenticated, `HF_XET_HIGH_PERFORMANCE=1`, `--max-workers 16`, pinned to the commit above. Exact command: [evidence/14](evidence/14-node-download-start.txt).
2. 77G on disk after the first 45 seconds. [evidence/14](evidence/14-node-download-start.txt)
3. Progress samples every 30 seconds, 106 GiB at 07:32:26 to 1,455 GiB at 07:40:28. [evidence/32](evidence/32-node-download-progress.txt)
4. The CLI reported "Fetching 112 files: 100% ... [08:39<00:00". [node-files/download.log.tail.txt](node-files/download.log.tail.txt)
5. Image `vllm/vllm-openai:kimi-k31`, digest `sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99`. [node-files/pull.log](node-files/pull.log)
6. Server started 07:41:16 with the recipe's B300 flags, plus `-p 127.0.0.1:8000:8000`, `HF_HUB_OFFLINE=1`, and `--revision`. Exact command: [evidence/16](evidence/16-node-server-start.txt).
7. At 07:49:48, GPU memory in use was 246,314 to 246,636 MiB per GPU, 1,925 GiB of 2,149 GiB in total. [evidence/17](evidence/17-node-gpu-memory-during-load.txt) That is 0.896 of each GPU, sampled before the server was ready. **TODO (unverified):** I believe vLLM's default memory fraction is 0.9, which would make this the server's reservation and not the model's footprint. Not checked against this image.
8. "Application startup complete." logged at 07:51:15. [evidence/18](evidence/18-node-server-ready.txt), [evidence/33](evidence/33-node-server-readiness-watch.txt)
9. `/v1/models` reported `max_model_len: 1048576`. [evidence/35](evidence/35-node-models-endpoint.txt)

## 5. Test prompt

1. One prompt, `reasoning_effort: low`, `max_tokens: 700`, sent twice back to back: 6.0 s at 101.8 output tok/s, then 4.1 s at 101.6 output tok/s. The first run used 609 completion tokens, 552 of them reasoning. [evidence/19](evidence/19-node-test-prompt-two-runs.txt)
2. The saved raw response is from an earlier send of the same prompt (543 completion tokens). It is not one of the two timed runs. [node-files/resp.json](node-files/resp.json)
3. This is a smoke test: one short prompt, one client, no concurrency. It says nothing about throughput under load or about answer quality.

## 6. Clients

1. **Open WebUI** (Docker, on a laptop through an SSH tunnel) reached the model with no changes. This is inferred: the server logged chat-completions 200s while it was in use ([evidence/24](evidence/24-server-request-counts.txt)), and a request from inside the container listed the model. I did not record a transcript of a chat through it.
2. **Codex CLI** against `/v1/responses` failed twice, for two separate reasons:
   - Codex versions: 0.155.1 for the first failure, 0.179.0 for the second (it updated itself in between), and 0.179.0 on the node. [evidence/36](evidence/36-codex-versions-in-session-records.txt), [evidence/37](evidence/37-node-codex-version.txt)
   - Codex sent reasoning effort `medium`, which is what my own Codex config sets. Server: `AssertionError: Unsupported thinking_effort='medium'; supported values are ['high', 'low', 'max'].` [evidence/22](evidence/22-codex-thinking-effort-error.txt)
   - With effort set to `high`: `Unknown message role 'developer' at index 0.` (HTTP 400). [evidence/23](evidence/23-codex-developer-role-error.txt)
3. A direct `/v1/responses` call with a plain string input returned 200. [evidence/21](evidence/21-codex-direct-responses-call-and-traceback.txt)
4. Fix: a small proxy on the node that rewrites role `developer` to `system` and forwards everything else. [node-files/kimi_proxy.py](node-files/kimi_proxy.py)
5. Through the proxy, `codex exec` returned "ready" (8,168 tokens used). [evidence/25](evidence/25-proxy-codex-test.txt)
6. Asked to run a shell command, the model issued the tool call; Codex rejected it because the run was non-interactive with no approver. [evidence/26](evidence/26-proxy-codex-tool-call-test.txt)
7. The proxy log has 54 `POST /v1/responses -> 200` lines with 2 to 4 roles rewritten per request, which includes an interactive Codex session run on the node afterward. [node-files/proxy.log](node-files/proxy.log)
8. **TODO (unverified):** I have no record of a Codex tool call completing end to end. The interactive session's content was not captured.

## 7. Shutdown and cost

1. Lambda's API has no billing or usage endpoint; the instance record carries `price_cents_per_hour: 7600`. [evidence/27](evidence/27-lambda-api-no-billing-endpoint.txt)
2. Terminate request sent 08:51:56; account showed 0 instances at 08:53:13. [evidence/31](evidence/31-lambda-terminate.txt)
3. Cost estimate: 07:30:13 to 08:51:56 is 81.7 minutes; at $76.00/hr that is $103.50 before tax. This is arithmetic from Lambda's timestamp and price, not a billed amount. **TODO:** replace with the invoice figure.

## Things I got wrong during the session

- Estimated three hours and about $228 for the test. It took under 90 minutes.
- Guessed the model would need two 8x B200 nodes before reading the recipe, which says one 8x B300 node.
- Read a closed AWS case with quota still 0 as a decline. The quota updated to 192 a few minutes later.
- Wrote a test script that assumed Docker without `sudo` and a system `pip`. Only its preflight stage ran; download and serve were run by hand.
