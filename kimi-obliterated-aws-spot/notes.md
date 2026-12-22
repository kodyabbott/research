# Run notes -- December 20 and 21, 2026 (all times UTC)

Running log: putting `OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED` on one AWS spot node, keeping the weights on EBS and S3 so a replacement node does not need Hugging Face, and pointing Codex at it. The report is [README.md](README.md). Sections 1 to 9 cover 2026-12-20; sections 10 to 12 cover 2026-12-21. Where an early section says something was untested and a later section tested it, the early line now says so.

These notes describe the original Claude Code session. Kody directed the work. The [evidence](evidence/) includes redacted commands and outputs. Some captures use UTC−7. For example, a session timestamp beginning `2026-12-20T18-01` falls at 01:01 UTC on December 21. The final section records the later publication review.

## 1. Choosing a model and a host

1. Hugging Face API searches for `abliterated`, `heretic`, `uncensored` and `obliterated`, sorted by trending, downloads and likes, about 18:44. The most-downloaded results were GGUF builds of Qwen4-35B-A3B, which fits a 128 GB Mac. [evidence/01](evidence/01-hub-search-ranked.txt)
2. Of the builds too large for the Mac, the one chosen: `OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED` at commit `0cd69a6683b54efb224f75cc78f88d40a760f36e`, 140 files, 1,561,359,041,519 bytes, 307 likes when read on 2026-12-20 (342 when re-read on 2026-12-21). Stock `moonshotai/Kimi-K3.1-Pro` is 112 files and 1,561,355,967,261 bytes, about 3 MB smaller. [evidence/02](evidence/02-hub-shortlist-sizes-licenses.txt), [evidence/67](evidence/67-hub-metadata-refetched.txt)
3. Lambda showed no available capacity for any of five B200 and B300 types at 18:45 or for the four I checked again at 18:55. Of the eight-GPU types in the first sample, only H100 and A100 showed capacity. [evidence/03](evidence/03-lambda-capacity-1845.txt), [evidence/06](evidence/06-aws-instance-specs-lambda-recheck.txt)
4. AWS at 18:54: "All P Spot Instance Requests" was 192 in us-east-1, 128 in us-west-2 and 8 in eu-west-2, ap-northeast-1, ap-northeast-2 and sa-east-1. On-demand P quota was 0 in all six. The us-east-1 request for 192 was closed; the other five were still open at 19:16. One `p6-b300.48xlarge` has 192 vCPUs. [evidence/04](evidence/04-aws-quotas-scores-spot-1854.txt), [evidence/06](evidence/06-aws-instance-specs-lambda-recheck.txt), [evidence/09](evidence/09-aws-quota-requests-status-1916.txt)
5. Spot placement score for one `p6-b300.48xlarge` at 19:42: 9 in use1-az6, 1 in use1-az2. In this account use1-az6 is us-east-1b ([2026-12-19 evidence/30](../kimi-k31-pro-8x-b300/evidence/30-aws-spot-placement-scores-later.txt)). Last spot price in us-east-1b: $71.1701/hr, stamped 14:00. [evidence/17](evidence/17-spot-recheck-deploy-compute.txt)
6. Civo: account quota 16 cores, 64,512 MB RAM, 400 GB disk. `lon1` lists `an.g1.b200sxm.x8` (220 cores, 2,621,440 MB, 7,000 GB) and `an.g1.b300sxm.x8` (80 cores, 1,875,968 MB, 1,000 GB). Not launchable on this quota. [evidence/05](evidence/05-civo-sizes-and-quota.txt), [evidence/07](evidence/07-civo-london-sizes-quota.txt)

## 2. What is different from stock Kimi K3.1 Pro

Compared through the Hub API (`?blobs=true`) against stock commit `c51ef0766d2cef8b78c972f97710245f9866c939`:

1. 94 of 96 weight shards differ by SHA-256; 2 are identical. [evidence/11](evidence/11-obliterated-vs-stock-files.txt)
2. `config.json`, `model.safetensors.index.json`, the tokenizer files and every `.py` file except one are byte-identical. [evidence/11](evidence/11-obliterated-vs-stock-files.txt)
3. `encoding_k3.py` differs by one hunk in how consecutive text parts of a message are merged before tokenizing. I read the diff; it adds no network, file or process calls. This matters because `--trust-remote-code` runs these files as root inside a privileged container. [evidence/12](evidence/12-encoding-k3-diff.txt) That first view was cut at 240 columns; the untruncated diff is in [evidence/72](evidence/72-card-line-and-full-encoding-diff.txt).
4. The pinned Lysios Community Model License v1.0 names Lysios Engineering and Venice. Sections 3 and 4 cover noncommercial use and separate permission for commercial use. [evidence/13](evidence/13-support-api-and-license.txt)

## 3. Infrastructure

Two CDK stacks in [infra/](infra/), region us-east-1, with the app-level tag `Project=kimi-spot`.

- **KimiSpotStorage:** a private S3 bucket and a 1,700 GiB gp3 volume in us-east-1b at 2,000 MiB/s and 8,000 IOPS. Deployed 19:39:37 to 19:40:25. [evidence/15](evidence/15-cdk-synth-settings.txt), [evidence/16](evidence/16-deploy-storage-stack.txt)
- **KimiSpotCompute:** a VPC with one public subnet in us-east-1b, an S3 gateway endpoint, a security group allowing SSH from one address, a node role, and an Auto Scaling group of at most one spot `p6-b300.48xlarge`. No custom maximum spot price. Deployed 19:42:07 to 19:45:16. [evidence/15](evidence/15-cdk-synth-settings.txt), [evidence/17](evidence/17-spot-recheck-deploy-compute.txt)
- **Node role:** read-write on the bucket's `weights/` prefix, read-only on `boot/`, attach and detach for the one volume, `ec2:DescribeVolumes`. A write to `boot/` from the node returned AccessDenied at about 20:06. [evidence/26](evidence/26-node1-ebs-flush-s3-copy-boot-upload.txt)
- **Image:** AWS "Deep Learning Base OSS Nvidia Driver GPU AMI (Ubuntu 24.04) 20261218", `ami-0f3444b701cb8ef7c`, whose description lists P6-B300. [evidence/10](evidence/10-aws-preflight.txt)
- **Correction during the session:** I first created the network, firewall, key and bucket by hand with the CLI, then deleted them and rebuilt in CDK for repeat deployments. [evidence/14](evidence/14-hand-made-resources-deleted.txt) That output shows one resource still tagged `Project=kimi-spot` after the deletions; I did not record which. The later sweeps found no leftover VPC, key pair or volume.
- The account had no default VPC or subnet in us-east-1b before this (the check printed nothing). [evidence/10](evidence/10-aws-preflight.txt)

## 4. Timeline of the first node

| Time | Event |
|---|---|
| 19:45:15 | Instance launch time reported by EC2 (spot, us-east-1b) |
| 19:46:51 | First SSH login |
| 19:47:22 | EBS volume attached and formatted; download and image pull started |
| 19:47:24 to 19:51:11 | `hf download`, 140 files, CLI reported 03:34 |
| 19:51:11 to 19:51:41 | All 140 files checked against the Hub's SHA-256 and Git blob ids: 140/140 match |
| 19:52:30 | vLLM container started from local NVMe |
| 19:58:23 | "Application startup complete" seen in the log |
| 19:52:30 to 20:05:37 | Copy to EBS, then flush to disk |
| 20:00:01 to 20:03:00 | Copy to S3: 141 objects, 1,561,359,041,519 bytes |

Sources for the table: [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt), [evidence/18](evidence/18-node1-launch-activity.txt), [evidence/19](evidence/19-node1-preflight-gpus-disks.txt), [evidence/20](evidence/20-node1-disks-ebs-download-start.txt), [evidence/21](evidence/21-node1-download-and-verify.txt), [evidence/22](evidence/22-node1-server-start-copies-start.txt), [evidence/23](evidence/23-node1-server-ready.txt), [evidence/26](evidence/26-node1-ebs-flush-s3-copy-boot-upload.txt).

Launch to ready: about 13 minutes. Container start to ready: 5 min 53 s (19:52:30 to 19:58:23). The files had been downloaded and checksummed minutes earlier on a node with 4,011 GiB of RAM, so they may have been served from the page cache; I did not check. The loader showed 7.28 s per shard group at 19:55:02. [evidence/23](evidence/23-node1-server-ready.txt)

Node as reported: eight "NVIDIA B300 SXM6 AC" at 275,040 MiB, 192 vCPUs, 4,011 GiB RAM, driver 620.70.10, Docker 29.10.2, about 28 TiB of instance store already mounted by the image at `/opt/dlami/nvme`. [evidence/19](evidence/19-node1-preflight-gpus-disks.txt)

Server: `vllm/vllm-openai@sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99`, fingerprint `vllm-0.1.dev24216+g266e88c05-tp8-9c081c8d`, the flags of the 2026-12-19 run ([kimi-k31-pro-8x-b300](../kimi-k31-pro-8x-b300/)) with `--served-model-name kimi-k31-obliterated` added, temperature changed from 1.0 to 0.95 in `--override-generation-config`, `--restart unless-stopped` added and `--revision` dropped. Full command in [node/bootstrap.sh](node/bootstrap.sh). `/v1/models` reported `max_model_len` 1,048,576. [evidence/22](evidence/22-node1-server-start-copies-start.txt), [evidence/24](evidence/24-node1-chat-test-developer-role.txt)

**First EBS check.** The script reported a match at 20:00:00 without first flushing the copy. Four minutes later the system-wide counter read `Dirty: 151924572 kB`. I cannot attribute that amount to a specific file or infer the cache state at 20:00. I flushed the volume by 20:05:37 and changed the script to flush before verifying. For a separate check I dropped the page cache and started verification at 20:10:25. All 140 files matched. [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt), [evidence/26](evidence/26-node1-ebs-flush-s3-copy-boot-upload.txt), [evidence/69](evidence/69-node1-cache-drop-and-recheck-start.txt), [evidence/33](evidence/33-node1-ebs-on-disk-recheck.txt)

## 5. Tests

1. One chat completion, `reasoning_effort: low`, `max_tokens: 700`, 103 prompt tokens: 206 completion tokens in 2.21 s of wall-clock time through the SSH tunnel, 93.2 per second. One request, not a benchmark. [evidence/24](evidence/24-node1-chat-test-developer-role.txt)
2. `/v1/responses` with a `developer`-role message, direct: HTTP 400, "Unknown message role 'developer' at index 0." Through the proxy on port 8001: HTTP 200. Same failure and same fix as on 2026-12-19. [evidence/24](evidence/24-node1-chat-test-developer-role.txt)
3. Codex on the Mac used the Kimi profile.
   - "Reply with exactly one word: ready" returned "ready". Codex reported 165,869 tokens used.
   - With `-s read-only` and `approval_policy="never"`, asked to run `wc -l words.txt` on a three-line file: Codex executed the command in its sandbox and the model answered "3". Codex reported 181,705 tokens for this run. The [December 19 test](../kimi-k31-pro-8x-b300/evidence/26-proxy-codex-tool-call-test.txt) failed at approval with a different model, command and host. [evidence/25](evidence/25-node1-codex-reply-and-tool-call.txt)

## 6. Not done or not verified

- **Recovery is partly tested (see section 10).** A fresh node booted unattended from the bucket's boot files and served from the EBS copy. Still untested: a replacement after a real spot reclaim, the S3-to-NVMe path, and a launch in a zone other than us-east-1b.
- **Billed price.** Figures here are list and last-observed spot prices, not an invoice.
- **Sampling.** The server command explicitly set temperature and `top_p` to 0.95. The card allows omitting `top_k`. I did not override `min_p`, `presence_penalty` or `repetition_penalty`. [evidence/11](evidence/11-obliterated-vs-stock-files.txt)
- **Prompt size.** For the local capture and the token counts from separate live tests, see section 7.
- **Why us-west-2 stopped at 128.** The AWS Support API returned SubscriptionRequiredException, so I could not read the case. [evidence/13](evidence/13-support-api-and-license.txt)
- **Answer quality and refusal behaviour.** Not evaluated.

## 7. After the first hand-over check

1. **Prompt size.** A local listener captured a 752,220-byte request. The 31 tool definitions serialized to 733,579 characters, including 714,327 under MCP. Nine connected-app namespaces totaled 649,074 of those. After I disabled apps and memories together, I measured 40,484 bytes and eight tools. For the separate shell test, Codex reported 175,598 tokens before the change and 10,627 after it. The server prompt counters increased by 353,585 and 34,928 respectively. The earlier 181,705-token test and the 175,598-token test differed by about 3%. These comparisons do not isolate one feature. [evidence/25](evidence/25-node1-codex-reply-and-tool-call.txt), [evidence/28](evidence/28-node1-codex-via-connect-script.txt), [evidence/29](evidence/29-codex-request-capture.txt), [evidence/30](evidence/30-codex-request-tools-by-server.txt), [evidence/31](evidence/31-codex-request-after-apps-off.txt)
2. **Unknown model names.** The December 20 server rejected `gpt-6-luna` and `gpt-6.1-terra`. The [December 19 excerpt](../kimi-k31-pro-8x-b300/evidence/24-server-request-counts.txt) does not identify the model names for those earlier 404s, so the connection is uncertain. [evidence/27](evidence/27-node1-404-model-names.txt)
   - A local capture for `gpt-6-luna` included a memory-writing prompt. Its request body measured 112,039 bytes. [evidence/29](evidence/29-codex-request-capture.txt)
   - The serialized input measured 111,185 characters. A metadata check found references to two earlier sessions and neither of the two test phrases. The node returned 404 for the same model name at 19:58:46. Its logs do not establish what that request contained. [evidence/27](evidence/27-node1-404-model-names.txt), [evidence/71](evidence/71-dec20-codex-sessions-app-calls-and-memory-helper.txt)
   - I found no app or MCP calls in the six first-launch session logs I checked. [evidence/71](evidence/71-dec20-codex-sessions-app-calls-and-memory-helper.txt)
   - I did not capture a `gpt-6.1-terra` request or establish its purpose.
3. **Tunnel script.** [connect.sh](connect.sh) finds the node by tag and opens the tunnel. The tool-call test passed through it at about 20:11. [evidence/28](evidence/28-node1-codex-via-connect-script.txt)
4. **Boot script hardening:** `attach` now retries for about five minutes, and `disks` waits up to two minutes for the image's own mount. Published to the bucket at about 20:19. [evidence/32](evidence/32-boot-script-hardening-published.txt) The second launch ran this script unattended (section 10), but the log shows no evidence of an attach retry.
5. **CDK check.** [evidence/32](evidence/32-boot-script-hardening-published.txt) `cdk diff` with `-c desired=1` shows no differences; with `-c desired=0` it changes only the group's desired capacity. When `sshCidr` selects the compute stack, [the app](infra/bin/app.ts) defaults to desired capacity zero unless overridden. Deploying it at zero scales the node down.

## 8. Operating it

- `./node.sh status`, `./node.sh down`, `./node.sh up` (see the comments in [node.sh](node.sh)).
- Terminating the instance in the console does not stop it; the group replaces it.
- After `down`, the EBS volume and the bucket keep billing until the storage stack is destroyed.
- `infra/package.json` and `infra/package-lock.json` are force-added because the repo's root `.gitignore` excludes those names.

## 9. Shutdown

1. I requested `cdk destroy KimiSpotCompute` at 21:21:03.
2. EC2 reports the instance's state change as "User initiated (2026-12-20 21:21:24 GMT)". It was still `shutting-down` at 21:31:30 and `terminated` at my next printed sample, 21:32:55 (the loop printed one sample in four). The destroy command finished at 21:32:28. [evidence/34](evidence/34-shutdown1-destroy-compute.txt), [evidence/35](evidence/35-shutdown1-state-check.txt), [evidence/36](evidence/36-shutdown1-terminated.txt), [evidence/37](evidence/37-shutdown1-sweep.txt)
   - A sweep at 21:40:52 found no instances, spot requests, Auto Scaling groups, VPCs or key pairs in us-east-1. Left: the storage stack, with the volume `available` and 145 objects (1,561,359,075,169 bytes) in the bucket. [evidence/37](evidence/37-shutdown1-sweep.txt)
3. From launch at 19:45:15 to the termination request at 21:21:24 was 96 min 9 s. Using the pre-launch spot rate of $71.1701/hr throughout gives $114.05. Price history shows a change at 21:00, so this is only an estimate. [evidence/17](evidence/17-spot-recheck-deploy-compute.txt), [evidence/57](evidence/57-cost-explorer-and-spot-history.txt)
4. I retained both copies of the weights in the storage stack for a restart test.
5. As of this shutdown, recovery had not been exercised. That changed on 2026-12-21; see section 10.

## 10. Second launch, 2026-12-21 (all times UTC)

The storage stack was still in place (volume `available`, 145 objects in the bucket), so this was the first run of the unattended boot path.

1. Checks before deploying, 00:25: spot placement score 9 for use1-az6 (us-east-1b); last spot price there $71.3342/hr (stamp 2026-12-20 21:00); P spot quota 192. The bucket's `boot/bootstrap.sh` was byte-identical to [node/bootstrap.sh](node/bootstrap.sh). `cdk diff` showed no differences for the storage stack. [evidence/38](evidence/38-launch2-signin-and-resources.txt), [evidence/39](evidence/39-launch2-spot-score-quota-bucket.txt), [evidence/40](evidence/40-launch2-boot-script-matches-bucket.txt), [evidence/41](evidence/41-launch2-cdk-diff.txt)
2. `cdk deploy KimiSpotCompute -c sshCidr=<ip>/32 -c desired=1` ran 00:27:58 to 00:30:54. The group launched a spot `p6-b300.48xlarge` in us-east-1b at 00:30:55. [evidence/42](evidence/42-launch2-deploy-compute.txt), [evidence/43](evidence/43-launch2-scaling-activity.txt)
3. The instance started the server unattended. I used SSH to observe it. The table combines boot and container logs, Docker metadata and tunnel checks.

   | Time | Event |
   |---|---|
   | 00:32:30 | First SSH login succeeded (read-only checks) |
   | 00:32:41 | cloud-init final stage; user data copied `bootstrap.sh` from the bucket |
   | 00:32:43 | `disks`: used the AMI's instance-store mount |
   | 00:32:47 | EBS mounted. `fetch` trusted a marker without rechecking the files. |
   | 00:32:47 to 00:37:57 | 5 min 10 s from selecting EBS to Docker start, including the image pull |
   | 00:37:57 | Docker recorded container start. The boot script logged the EBS model directory at 00:37:59. |
   | 00:58:11 | "Loading weights took 1118.38 seconds" (18 min 38 s) |
   | 00:58:17 | "Model loading took 193.44 GiB memory and 1142.699115 seconds" for one worker. The other seven reported slightly different times. |
   | 01:01:04 | `/v1/models` answered through the tunnel (polled every 5 s; not ready at 00:58:39) |

   Sources: [evidence/44](evidence/44-launch2-first-ssh.txt), [evidence/45](evidence/45-launch2-boot-log.txt), [evidence/46](evidence/46-launch2-load-progress-0043.txt), [evidence/47](evidence/47-launch2-load-progress-0047.txt), [evidence/48](evidence/48-launch2-load-progress-0052.txt), [evidence/49](evidence/49-launch2-weights-loaded-0058.txt), [evidence/50](evidence/50-launch2-ready-0101.txt), [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt).

4. **Launch to ready: about 30 minutes** (00:30:55 to 01:01:04). The first node took about 13 minutes including the Hugging Face download.
   - EBS reads totaled 1,466 GiB when sampled after the load. Dividing by 1,118 seconds gives about 1,343 MiB/s, below the 2,000 MiB/s provisioned. At 8,000 IOPS this implies about 172 KiB per operation. The write sample showed 7,999.80 operations/s and 1,997.53 MB/s. I did not measure read sizes or vary IOPS, so a read bottleneck at that setting remains a hypothesis. [evidence/46](evidence/46-launch2-load-progress-0043.txt), [evidence/47](evidence/47-launch2-load-progress-0047.txt), [evidence/48](evidence/48-launch2-load-progress-0052.txt), [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt), [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt)
   - The second node reported 44 GiB of `buff/cache` after 285 GiB of reads. That host-wide snapshot cannot establish cache bypass on either node. The first node had just checksummed the files. These runs do not isolate EBS versus NVMe performance. [evidence/46](evidence/46-launch2-load-progress-0043.txt)
   - Not measured: S3 to local NVMe on a fresh node. The upload direction took about 3 minutes on the first node (section 4), which suggests it would beat EBS, but that is an expectation, not a result.
   - The image pull ran in sequence with other boot steps on the second launch. I did not measure the pull in isolation.
5. Tests at 01:01, through the tunnel opened by [connect.sh](connect.sh):
   - Chat completion on port 8000: 400 completion tokens in 4.05 s, 98.8 tokens/s (one request, includes time to first token). [evidence/51](evidence/51-launch2-chat-and-codex-test.txt)
   - Codex 0.179.0, `codex exec -p kimi --sandbox read-only -c 'approval_policy="never"'`, asked to run `wc -l words.txt`: answered "3" (correct), 25,999 tokens. [evidence/51](evidence/51-launch2-chat-and-codex-test.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt)
   - The three local session logs show commands to read personal instructions. One of the tests visibly succeeded in reading a file outside the test folder. [evidence/52](evidence/52-launch2-codex-agents-file.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt)
     - The line-count test requested the primary file.
     - The second test requested the primary file and one import. The session log shows an aborted turn.
     - The interactive session requested the primary file and three imports. Its metadata named the Kimi provider. [evidence/70](evidence/70-launch2-third-session-model-and-provider.txt)
   - The second launch used 25,999 tokens for the line-count test, versus 10,627 in an earlier run. The prompts also differed. I cannot attribute the increase to the file reads alone. [evidence/31](evidence/31-codex-request-after-apps-off.txt), [evidence/51](evidence/51-launch2-chat-and-codex-test.txt)
   - I searched the server and proxy logs for two private strings and `words.txt`. I checked the server log for `single word ready` as well. The searches found zero matches, even for controls. The first attempt to parse local sessions failed. The next check captured the commands. Without the outbound request bodies, I cannot establish which file contents reached the node. [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt), [evidence/54](evidence/54-launch2-node-log-search.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt)
6. GPU memory after load: 257,480 MiB used of 275,040 MiB on seven GPUs and 257,608 MiB on the eighth (`nvidia-smi`), about 251 GiB each. [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt)
7. At this point the node was still running without a custom price cap or a shutdown timer.

## 11. Second shutdown, 2026-12-21 (all times UTC)

1. I ran `./node.sh down` at 02:03:44. This was the first use of `down`; it worked. [evidence/58](evidence/58-shutdown2-node-sh-down.txt)
2. The group began "Terminating EC2 instance" at 02:03:55. EC2 reports "User initiated (2026-12-21 02:03:56 GMT)". The instance was still `shutting-down` at 02:13:37 and `terminated` at my next sample, 02:13:48. The group's activity record ends at 02:13:40. [evidence/58](evidence/58-shutdown2-node-sh-down.txt), [evidence/59](evidence/59-shutdown2-wait-and-sweep.txt), [evidence/60](evidence/60-shutdown2-terminated.txt)
3. The SSH tunnel process exited on its own when the node went down.
4. Left in place, unlike the first shutdown: the compute stack (network, firewall, role, key pair, launch template, and the group at desired 0). The storage stack is unchanged; the volume is `available`.
5. At 02:14:41 the instance's one-time spot request still read `active / fulfilled`. At 02:15:31 it read `closed / instance-terminated-by-user`, with 0 instances in any live state. [evidence/61](evidence/61-shutdown2-spot-request-lag.txt), [evidence/62](evidence/62-shutdown2-spot-request-closed.txt)
6. Launch to termination request took 93 min 1 s. At $71.3342/hr the second node would cost $110.59, bringing both estimates to $224.64 before storage. The Cost Explorer query at 01:59 returned no EC2 line over $0.005 per service per day. See the [cost assumptions](README.md#cost-and-shutdown) for storage. [evidence/08](evidence/08-aws-p6-b300-network-storage.txt), [evidence/57](evidence/57-cost-explorer-and-spot-history.txt)
7. `./node.sh up` is still untested.

## 12. Full teardown, 2026-12-21 (all times UTC)

1. `cdk destroy --all` ran 02:45:25 to 02:46:38 and reported both stacks destroyed. [evidence/63](evidence/63-teardown-destroy-all.txt) The compute stack had to go as well because it imports the storage stack's outputs.
2. This deleted both copies of the weights: the EBS volume and the 145 objects in the bucket. Starting again from scratch would require restoring the boot assets or starting manually, then downloading the weights again.
3. The 02:46:46 sweep found zero active project stacks, live instances, volumes, snapshots, Kimi buckets, VPCs, Auto Scaling groups, launch templates, key pairs, open spot requests, Kimi IAM roles and Elastic IPs. [evidence/64](evidence/64-teardown-sweep.txt)
4. One leftover: the log group of the helper function that empties the bucket on delete. It was empty when I looked; I deleted it by hand. Afterwards: 0 Kimi log groups, 0 Kimi Lambda functions. [evidence/65](evidence/65-teardown-leftover-log-group.txt), [evidence/66](evidence/66-teardown-log-group-deleted.txt)
5. The sweep covered the AWS resources listed above. It did not inspect objects in the pre-existing CDK staging bucket.
6. Storage existed from about 19:40 on December 20 to 02:46 on December 21, about 7.1 hours. This sweep cannot establish final charges.

## 13. Things checked while writing the report, 2026-12-21

1. The model configuration contains vision settings and an image placeholder token. I tested only text. I saw no image or video generation route. I did not test `/v1/messages`. [evidence/56](evidence/56-model-modalities-and-server-routes.txt)
2. Hub metadata re-read at 02:52:51: both repos at the same commits as on 2026-12-20. [evidence/67](evidence/67-hub-metadata-refetched.txt)
3. **Defects found in review.** The boot script trusts local markers, the host mounts EBS read-write, and the verifier ignores extra files. A flush can leave data cached. On a failed `persist` check the verifier prints a mismatch and summary, but the script can continue without a marker. A failed `fetch` can leave a paid node idle. See [Known defects](README.md#known-defects-in-the-code-as-it-ran). The “still running” messages from `pgrep -f verify.py` can match the checking shell itself. [evidence/32](evidence/32-boot-script-hardening-published.txt), [evidence/33](evidence/33-node1-ebs-on-disk-recheck.txt)
4. **Corrections made to these notes at this point:** the header (it said there was no report and no evidence files); section 1 item 2 (it said the repo was the same size as stock; it is about 3 MB larger with 28 more files); section 6 (a bullet said the Codex prompt size was not investigated, which section 7 had already answered); section 7 item 2 (it stated which Codex helper uses which model name as fact; only one of the two was captured); section 9 item 5 (recovery).

## 14. Review, 2026-12-21

The repository’s three reviewers examined the first draft. The following summarizes the original review before the local history was rebuilt.

1. **URL audit.** The [source list](session-urls.md) distinguishes the pages linked for readers from the API results and raw files used in the run. The initial review also opened the HTML recipe.
2. **source-verifier.** 21 findings. It stopped at its turn limit and reported on request, so its link check was by eye and it did not open every evidence file. The ones that mattered:
   - Two claims had no evidence file (the S3 copy time; the page-cache mistake). Added as evidence 68 and 69.
   - My redaction rule for the account ID had replaced 12-digit parameter counts in evidence 02. Fixed.
   - These notes said EBS was slower than local NVMe while the report said the runs could not show that. Aligned.
   - Several citations pointed at files that did not contain the fact. Corrected.
   - It confirmed the Hub metadata, quoted strings and teardown record.
3. **adversarial-reviewer.** 4 blockers, 11 should-fix, 11 nits.
   - Blocker: the report said code on the node could not change what the next node boots. False; see the README's "Known defects". The second launch also verified nothing at boot.
   - Blocker: the warning omitted personal file reads, the available app tools and a memory request. The follow-up separates local observations from what the remote logs establish.
   - Blocker: the log searches could not rule out disclosure.
   - Blocker: several evidence files still contained private details. See the follow-up below.
   - The review also prompted a closer look at IOPS, cache use, the 30-minute startup and the limits of the interruption evidence.
4. **Not acted on.**
   - The scripts preserve the code used for the runs. I did not test changes on AWS after teardown.
   - The review questioned whether the `blkid` fallback in `attach` could damage a populated volume. I did not test that failure path.
   - The banner names the model used for the original session and credits the follow-up review.
   - The repository index still omits this project.

## 15. Publication review, 2026-12-22

OpenAI Codex checked the corrections against the original session, all 72 evidence records, the scripts and the December 19 run. It traced the background output in [record 48](evidence/48-launch2-load-progress-0052.txt) to the command that produced it. The original description incorrectly attributed it to record 47.

- The review found additional private details in commands, prompt snippets, session metadata and account output. The publication history groups the cleaned records by stage and excludes the private drafts.
- The report now distinguishes a local request capture from a request observed on the server. It also separates host-wide cache measurements from claims about a particular file, and the observed restart from an untested spot interruption.
- The review checked the cost arithmetic, file counts, timing, source links and the distinction between provisioning infrastructure and uploading boot files. It also matched the sizes and digests of all 140 manifest entries to the Hub metadata. It did not repeat the GPU runs, verify a final invoice or change the scripts.
