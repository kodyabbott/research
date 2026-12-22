# Kimi K3.1 Pro OBLITERATED on one AWS spot node

<!-- AI-ASSISTED-NOTE -->
> [!NOTE]
> This is an AI-assisted research report. Research was conducted collaboratively using Claude Code (Anthropic, Claude Mythos 5.2). OpenAI Codex reviewed the corrections and prepared the public files. For more information, see the [main research repository](https://github.com/kodyabbott/research).
<!-- /AI-ASSISTED-NOTE -->

**Dates:** December 20 and 21, 2026. All times are UTC. All prices are as read on those dates.

This follows the [December 19 run](../kimi-k31-pro-8x-b300/), where stock Kimi K3.1 Pro ran on a rented Lambda node and the recorded Codex tool call failed. This time I wanted three things:

1. An abliterated build of the same model running on AWS spot capacity.
2. Codex completing a real tool call against it.
3. The weights kept on AWS storage, so a replacement node could restart without downloading them again.

Kimi ran and Codex completed the tool call. The second node started on its own from the saved weights, but it took 30 minutes. The first node took 13 minutes including the download. AWS never reclaimed either node, so the runs tell us little about recovery from an interruption.

Claude Code ran the commands at my direction. "I" below covers both of us; the Codex section says where a session was mine alone.

This is two launches of one node each, a few short prompts, and no evaluation of the model's answers or of its refusal behaviour. It is a smoke test, not a benchmark.

## Result

`OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED` (1,561.4 GB by the Hub's byte total) ran twice on a single AWS `p6-b300.48xlarge` spot node in us-east-1b.

| | First launch, Dec 20 | Second launch, Dec 21 |
|---|---|---|
| Weights came from | Hugging Face, downloaded to local NVMe in 3 min 34 s | The EBS volume written during the first launch; no download |
| Who started the server | Started by hand over SSH | The boot script, from instance user data; nobody logged in to start it |
| Launch to server ready | 19:45:15 to 19:58:23, about 13 minutes | 00:30:55 to 01:01:04, about 30 minutes |
| Container start to ready | 19:52:30 to 19:58:23, 5 min 53 s | 00:37:57 to 01:01:04, 23 min 7 s |
| EBS selection to container start, including image pull | Not timed separately | 5 min 10 s |
| One chat request | 206 tokens in 2.21 s, 93.2 per second | 400 tokens in 4.05 s, 98.8 per second |
| Codex tool call (`wc -l` on a three-line file) | Correct answer | Correct answer |
| Launch to terminate request | 96.2 minutes, about $114 | 93.0 minutes, about $111 |

Sources: first launch [evidence/18](evidence/18-node1-launch-activity.txt), [evidence/21](evidence/21-node1-download-and-verify.txt), [evidence/22](evidence/22-node1-server-start-copies-start.txt), [evidence/23](evidence/23-node1-server-ready.txt), [evidence/24](evidence/24-node1-chat-test-developer-role.txt), [evidence/25](evidence/25-node1-codex-reply-and-tool-call.txt); second launch [evidence/43](evidence/43-launch2-scaling-activity.txt), [evidence/45](evidence/45-launch2-boot-log.txt), [evidence/50](evidence/50-launch2-ready-0101.txt), [evidence/51](evidence/51-launch2-chat-and-codex-test.txt), [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt); shutdowns [evidence/35](evidence/35-shutdown1-state-check.txt), [evidence/58](evidence/58-shutdown2-node-sh-down.txt). The full timelines are in [notes.md](notes.md), sections 4 and 10.

**How to read three of those rows.**

- **Launch to ready.** One run each, and the two runs differ in more than where the weights sat.
  - The first node pulled the image while the download ran; the second pulled it first and loaded after. [evidence/20](evidence/20-node1-disks-ebs-download-start.txt), [evidence/45](evidence/45-launch2-boot-log.txt)
  - "Ready" was measured differently: on the first node by a log line polled on the node every 10 seconds, on the second by the models endpoint polled through the tunnel every 5 seconds. [evidence/23](evidence/23-node1-server-ready.txt), [evidence/50](evidence/50-launch2-ready-0101.txt)
  - The progress display read 7.28 seconds per group at 7/12 on the first node and about 97 at 8/12 on the second. Only the second run has a final average here, 93.20 seconds per group. [evidence/23](evidence/23-node1-server-ready.txt), [evidence/48](evidence/48-launch2-load-progress-0052.txt), [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt)
  - The first node had just checksummed the weights on a machine with 4,011 GiB of RAM. Some reads could have hit the page cache. The second node showed 44 GiB in `buff/cache` after 285 GiB of EBS reads. That host-wide sample cannot tell us how many reads hit the cache on either launch. [evidence/19](evidence/19-node1-preflight-gpus-disks.txt), [evidence/46](evidence/46-launch2-load-progress-0043.txt)
  - The restart from the saved copy took longer than the first launch. These two runs cannot isolate the effect of EBS versus local NVMe.
- **Speed.** Completion tokens divided by total request time, so it includes the wait for the first token. One request per launch, with different prompts and token limits. The two figures are not comparable with each other or with the December 19 figure.
- **Cost.** I multiplied each runtime by the last spot price observed before launch. At 01:59 UTC on December 21 the Cost Explorer query returned no EC2 line above its $0.005 per-service daily filter. The data was still preliminary. The amounts below are estimates. [evidence/57](evidence/57-cost-explorer-and-spot-history.txt)

## What I ran

- **Model:** [OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED) at commit `0cd69a6683b54efb224f75cc78f88d40a760f36e`: 140 files, 1,561,359,041,519 bytes. Its model card calls it "an abliterated, unrestricted variant of Kimi K3.1 Pro". That is the publisher's description, from the [card at that commit](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED/blob/0cd69a6683b54efb224f75cc78f88d40a760f36e/README.md); I tested none of the card's claims. The quoted line, which goes on to say the build is hosted by a provider, is captured in [evidence/72](evidence/72-card-line-and-full-encoding-diff.txt). Commit, file count and size: [evidence/02](evidence/02-hub-shortlist-sizes-licenses.txt), [evidence/67](evidence/67-hub-metadata-refetched.txt)
- **How it differs from stock**, compared file by file through the Hub API against [moonshotai/Kimi-K3.1-Pro](https://huggingface.co/moonshotai/Kimi-K3.1-Pro) at commit `c51ef0766d2cef8b78c972f97710245f9866c939`: [evidence/11](evidence/11-obliterated-vs-stock-files.txt), [evidence/12](evidence/12-encoding-k3-diff.txt)
  - 94 of 96 weight shards differ by SHA-256.
  - `config.json`, the weight index, the tokenizer files and every Python file but one are byte-identical.
  - `encoding_k3.py` differs by one hunk, in how consecutive text parts of a message are merged before tokenizing. The full diff, untruncated, is in [evidence/72](evidence/72-card-line-and-full-encoding-diff.txt): 10 lines added and 9 removed, the longest 76 characters. It adds no imports and no network, file or process calls.
- **Integrity, first launch:** every one of the 140 files was checked after download against the Hub's SHA-256 (102 large files) or Git blob id (38 small files, which include all the Python). 140 of 140 matched. The checker is [node/verify.py](node/verify.py) and the expected values are in [node/manifest.json](node/manifest.json), which was built from the Hub API at the pinned commit and can be rebuilt the same way. That check covers the listed files at download time. It says nothing about extra files in the directory, later writes or the safety of the code. [evidence/21](evidence/21-node1-download-and-verify.txt)
- **Integrity, second launch:** nothing was checked at boot. The boot script found a marker file on the EBS volume and served from it. The last check of that copy was about four hours earlier, and the volume had stayed mounted read-write on the first node for most of an hour after it. [evidence/45](evidence/45-launch2-boot-log.txt), [evidence/33](evidence/33-node1-ebs-on-disk-recheck.txt)
- **License.** The [pinned license](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED/raw/0cd69a6683b54efb224f75cc78f88d40a760f36e/LICENSE) is the Lysios Community Model License v1.0. Sections 3 and 4 limit the grant to noncommercial use and describe a separate agreement for commercial use. [evidence/13](evidence/13-support-api-and-license.txt)
- **Server:** `vllm/vllm-openai` at digest `sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99`, the same image as December 19. The server reported its build as `vllm-0.1.dev24216+g266e88c05`. [evidence/21](evidence/21-node1-download-and-verify.txt), [evidence/24](evidence/24-node1-chat-test-developer-role.txt) See the [December 19 image digest](../kimi-k31-pro-8x-b300/node-files/pull.log).
- **Flags.** I started with the [December 19 command](../kimi-k31-pro-8x-b300/evidence/16-node-server-start.txt) from the [vLLM B300 recipe](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300). This time I pinned the image by digest, mounted the local model directory read-only in place of the writable Hub cache, dropped `--revision`, added a served model name and set `--restart unless-stopped`. I lowered the temperature from 1.0 to 0.95 and kept `top_p` at 0.95. The card allows omitting `top_k`. I left it out and did not override `min_p`, `presence_penalty` or `repetition_penalty`. See [the boot script](node/bootstrap.sh) and [evidence/11](evidence/11-obliterated-vs-stock-files.txt).
- **Hardware as reported by the node:** eight "NVIDIA B300 SXM6 AC" at 275,040 MiB each, 192 vCPUs, 4,011 GiB of RAM, and about 28 TiB of local NVMe already mounted by the machine image. [evidence/19](evidence/19-node1-preflight-gpus-disks.txt)
- **Modalities.** I tested text input and text output. The config includes vision settings and an image placeholder. I found no image or video generation endpoint in the route list. [evidence/56](evidence/56-model-modalities-and-server-routes.txt)

**Do not copy this setup onto a machine you care about.** `--trust-remote-code` runs Python from the model repository as root inside a `--privileged`, `--ipc=host` container, which is effectively root on the host. I diffed that Python against stock, but I did not review the stock code itself, and the manifest check only covered the listed files.

What this run exposed, beyond the node itself:

- **Network access.** The node ran in a public subnet. The [security group](infra/lib/compute-stack.ts) allowed all outbound traffic. [evidence/15](evidence/15-cdk-synth-settings.txt)
- **Local file reads.** The read-only sandbox let Codex read a personal file outside the test directory. Some commands ran with approvals set to `never`. I would treat the files those sessions accessed as potentially exposed. I did not test access to credentials. [evidence/25](evidence/25-node1-codex-reply-and-tool-call.txt), [evidence/52](evidence/52-launch2-codex-agents-file.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt)
- **Connected apps.** A local capture showed tools from at least nine connected apps before I disabled apps and memories. I found no recorded app or MCP tool calls in the six first-launch sessions I checked. The capture shows which tools the client offered locally. I did not record the corresponding request bodies at the node. [evidence/29](evidence/29-codex-request-capture.txt), [evidence/30](evidence/30-codex-request-tools-by-server.txt), [evidence/31](evidence/31-codex-request-after-apps-off.txt), [evidence/71](evidence/71-dec20-codex-sessions-app-calls-and-memory-helper.txt)
- **Memory requests.** The local listener captured a `gpt-6-luna` request with a 112,039-byte body. Its serialized input was 111,185 characters and referenced two earlier session logs. The metadata check found neither test phrase. The node logged the same model name at 19:58:46 and returned HTTP 404. I cannot tell what those remote requests contained. [evidence/27](evidence/27-node1-404-model-names.txt), [evidence/29](evidence/29-codex-request-capture.txt), [evidence/71](evidence/71-dec20-codex-sessions-app-calls-and-memory-helper.txt)
- **SSH.** [connect.sh](connect.sh) uses `StrictHostKeyChecking=accept-new`, which trusts a new host key on first connection.

## Where a node could be had

- **Lambda**, where the December 19 run happened, showed no capacity for any B200 or B300 type at 18:45 on December 20, and none for the four of those five types I re-checked at 18:55. [evidence/03](evidence/03-lambda-capacity-1845.txt), [evidence/06](evidence/06-aws-instance-specs-lambda-recheck.txt)
- **AWS** had enough P Spot quota in one of the six regions checked. "All P Spot Instance Requests" read 192 in us-east-1, 128 in us-west-2 and 8 in four other regions; on-demand P quota was 0 in all six. One `p6-b300.48xlarge` has 192 vCPUs, so only us-east-1 met the quota requirement in that sample. [evidence/04](evidence/04-aws-quotas-scores-spot-1854.txt), [evidence/06](evidence/06-aws-instance-specs-lambda-recheck.txt), [evidence/09](evidence/09-aws-quota-requests-status-1916.txt)
  - The spot placement score for one node was 9 of 10 in zone use1-az6 and 1 in use1-az2. [evidence/17](evidence/17-spot-recheck-deploy-compute.txt) In this account use1-az6 is us-east-1b, per the [December 19 evidence](../kimi-k31-pro-8x-b300/evidence/30-aws-spot-placement-scores-later.txt).
  - The Support API returned `SubscriptionRequiredException`, so I could not check the reason for the limit in us-west-2. [evidence/13](evidence/13-support-api-and-license.txt)
- **Civo** lists 8x B200 and 8x B300 sizes in London, but the account quota was 16 cores and 64,512 MB of RAM. [evidence/05](evidence/05-civo-sizes-and-quota.txt), [evidence/07](evidence/07-civo-london-sizes-quota.txt)

The model choice came from a Hub search for abliterated and uncensored builds. The most-downloaded results were GGUF builds of Qwen4-35B-A3B, a model that [already runs on my Mac](../qwen4-35b-a3b-m5-max/). Of the larger ones I chose this build; stock Kimi K3.1 Pro had already run on the same GPU type and server image on December 19. Another abliterated Kimi build of the same size, `moeadham/Kimi-K3.1-Pro-abliterated`, had more downloads (2,638 against 1,679) and fewer likes (42 against 307). I did not compare the two. [evidence/01](evidence/01-hub-search-ranked.txt), [evidence/02](evidence/02-hub-shortlist-sizes-licenses.txt)

## How it was built

The [CDK app](infra/) provisions storage and compute in separate stacks. I first created the network, firewall, key and bucket by hand, then deleted those resources and switched to CDK. The first node came up without a boot script. I started the server manually and uploaded four boot files to S3 for subsequent launches. CDK alone does not populate that prefix. [evidence/14](evidence/14-hand-made-resources-deleted.txt), [evidence/15](evidence/15-cdk-synth-settings.txt), [evidence/20](evidence/20-node1-disks-ebs-download-start.txt), [evidence/26](evidence/26-node1-ebs-flush-s3-copy-boot-upload.txt)

- **Storage stack:** a private S3 bucket and a 1,700 GiB gp3 volume provisioned at 2,000 MiB/s and 8,000 IOPS. [evidence/15](evidence/15-cdk-synth-settings.txt), [evidence/16](evidence/16-deploy-storage-stack.txt)
- **Compute stack.** A VPC with one public subnet, no NAT, an S3 gateway endpoint, SSH from one address and an Auto Scaling group for at most one spot node. The group can request a replacement while desired capacity is one. We set no `SpotMaxPrice`, so the [AWS default](https://docs.aws.amazon.com/autoscaling/ec2/userguide/mixed-instances-groups-set-up-overview.html) was the on-demand rate ($142.416 an hour in the [December 19 report](../kimi-k31-pro-8x-b300/)). [evidence/15](evidence/15-cdk-synth-settings.txt), [evidence/17](evidence/17-spot-recheck-deploy-compute.txt)
- **Node permissions.** The role had read-write access to `weights/`, read access to `boot/` and permission to attach and detach the weights volume. A test write to `boot/` returned `AccessDenied`. That left the model files on the other storage paths writable. [evidence/15](evidence/15-cdk-synth-settings.txt), [evidence/26](evidence/26-node1-ebs-flush-s3-copy-boot-upload.txt)
- **Ports:** the model server and the proxy bind to `127.0.0.1` on the node. I reached them through an SSH tunnel ([connect.sh](connect.sh)). [evidence/22](evidence/22-node1-server-start-copies-start.txt) The security group allowed SSH from one address and nothing else inbound. [evidence/15](evidence/15-cdk-synth-settings.txt)
- **Boot.** [User data](infra/lib/compute-stack.ts) tries to download [bootstrap.sh](node/bootstrap.sh) from S3. If the copy fails, the node waits for an operator. Otherwise the script checks EBS and local NVMe for a marker. It trusts either marked directory. If both lack markers, it downloads from the marked S3 copy or falls back to Hugging Face and checks the files against the manifest.

I initially trusted the EBS check too soon. The log recorded success at 20:00:00. At 20:04:09 the host still reported `Dirty: 151924572 kB` and writes to EBS were in progress. The counter covers the whole host, so it cannot tell us how much of this copy was unwritten at 20:00. I flushed the volume, dropped the page cache and reran the check. All 140 files matched. [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt), [evidence/26](evidence/26-node1-ebs-flush-s3-copy-boot-upload.txt), [evidence/69](evidence/69-node1-cache-drop-and-recheck-start.txt), [evidence/33](evidence/33-node1-ebs-on-disk-recheck.txt)

## Restarting from the saved weights

After the first shutdown I kept the storage stack and destroyed the compute stack. About three hours later I deployed the compute stack again and did not log in to start anything.

- **What worked:** the node fetched the boot script, mounted the volume, found the copy marked as verified and started the server by itself. [evidence/45](evidence/45-launch2-boot-log.txt)
- **Where the 30 minutes went.** [evidence/43](evidence/43-launch2-scaling-activity.txt), [evidence/45](evidence/45-launch2-boot-log.txt), [evidence/46](evidence/46-launch2-load-progress-0043.txt), [evidence/50](evidence/50-launch2-ready-0101.txt), [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt)
  - 1 min 48 s from launch to the boot script starting.
  - 5 min 10 s from selecting EBS at 00:32:47 to Docker starting the container at 00:37:57, including the image pull. The script logged the start two seconds later.
  - About 1 min 35 s from container start to the start of the timed weight load. [evidence/46](evidence/46-launch2-load-progress-0043.txt)
  - 18 min 38 s loading weights. The server log says "Loading weights took 1118.38 seconds".
  - About 3 minutes from weights loaded to the port answering.
- **The load averaged about two thirds of the volume's provisioned rate.** The volume's read counter showed 1,466 GiB when I read it a few minutes after the load. Over the 1,118-second load that is about 1,343 MiB/s, against 2,000 MiB/s provisioned. Rates between successive samples were similar. The cumulative reads were 285, 617 and 1,031 GiB at 00:43:10, 00:47:23 and 00:52:38. [evidence/46](evidence/46-launch2-load-progress-0043.txt), [evidence/47](evidence/47-launch2-load-progress-0047.txt), [evidence/48](evidence/48-launch2-load-progress-0052.txt), [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt)
  - My best guess at the limit is the volume's 8,000 IOPS setting. At 8,000 operations a second, 1,343 MiB/s is about 172 KiB per read, and reaching 2,000 MiB/s would need reads of 256 KiB or more. When I wrote to the same volume it ran at 7,999.80 operations a second and 1,997.53 MB/s. [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt)
  - That is a hypothesis. I did not measure the loader's read size or try a higher IOPS setting.
- **Not tested:** copying from S3 to local NVMe and loading from there. Uploading all 1,561 GB to S3 from the first node took about 3 minutes (20:00:01 to 20:03:00, [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt)), which makes me expect that path to be faster than EBS. That is an expectation.
- **Not tested.** AWS never reclaimed a node. Both launches attached the volume without an observed retry. The logs do not record individual failed attach attempts.
- **Other zones.** The group used a single zone. To try another zone we would have to change the deployment. The S3 fallback went untested.

The second node took 30 minutes to become ready after launch. That missed my goal of a quick restart. I cannot put a lower bound on downtime after a real reclaim.

- Both shutdowns spent about ten minutes in `shutting-down`. The script allows about five minutes of retries if the volume is still attached to the old node. Depending on when a replacement launched, it could end up on the untested S3 path. [evidence/35](evidence/35-shutdown1-state-check.txt), [evidence/36](evidence/36-shutdown1-terminated.txt), [evidence/58](evidence/58-shutdown2-node-sh-down.txt), [evidence/60](evidence/60-shutdown2-terminated.txt)
- The spot quota covers exactly one node. I do not know whether a node that is shutting down still counts against it.
- Spot capacity for the replacement is not guaranteed.

## Known defects in the code as it ran

The scripts preserve the versions used for the second launch. The notes and evidence record the earlier changes. I have left the behavior and original comments intact so the results can be checked against that code.

- **A node can alter what the next node runs.** The boot script mounts the EBS volume read-write and leaves it so. The container gets the model directory read-only, but it is `--privileged`, which is no barrier. So the model repository's Python, which runs as root, could rewrite the Python on the volume, and the next node would load it unchecked. The node role can also write and delete under the bucket's weights prefix.
- **The boot script trusts a marker file.** If the marker is present on EBS or local NVMe, `fetch` serves from there without re-checking anything. A comment in `serve` says the Python files are checked against the manifest by `fetch`; that is true only on the download paths.
- **The checker ignores extra files.** [node/verify.py](node/verify.py) checks the files named in the manifest and nothing else, so a file added to the directory passes.
- **The EBS check can read cached data.** In the revised [boot script](node/bootstrap.sh), `persist` flushes writes but leaves the cache in place. A failed checksum check prints mismatches and a summary. The `&&` chain skips the marker on failure, but the script can continue to S3 and exit successfully. The separate check after dropping the cache finished by 20:26:58. See [verify.py](node/verify.py) and [evidence/68](evidence/68-node1-persist-log-and-dirty-pages.txt), [evidence/69](evidence/69-node1-cache-drop-and-recheck-start.txt), [evidence/33](evidence/33-node1-ebs-on-disk-recheck.txt).
- **A failed boot costs money quietly.** If `fetch` fails, user data exits and nothing alerts. The group only checks that the instance is up, so the node would idle at the spot price with no timer.
- **Several comments overstate the safeguards.** The [compute stack](infra/lib/compute-stack.ts) overstates what the read-only boot prefix and metadata hop limit guarantee for a privileged container. The [storage stack](infra/lib/storage-stack.ts) calls 8,000 IOPS the maximum. [AWS lists up to 80,000 for gp3](https://docs.aws.amazon.com/ebs/latest/userguide/general-purpose.html). Its stated 2,000 MiB/s throughput limit matches [evidence/08](evidence/08-aws-p6-b300-network-storage.txt).
- **The image pull is serial.** `docker run` pulls the image after the script selects the weights. The operations did not overlap on the second launch.
- **Rerun and region caveats.** Despite its opening comment, [bootstrap.sh](node/bootstrap.sh) replaces the container and its untested disk fallback creates and formats a RAID array. [node.sh](node.sh) always quotes the us-east-1b spot price even if the [CDK app](infra/bin/app.ts) uses another zone.

## Codex

Codex CLI 0.179.0 ran on my Mac, pointed at the node through the tunnel with a separate profile file.

- **The December 19 fix still applies.** A responses request with a `developer`-role message returned HTTP 400, "Unknown message role 'developer' at index 0." Through the same small proxy as before, which renames that role to `system`, it returned HTTP 200. The proxy is [node/kimi_proxy.py](node/kimi_proxy.py); the caveats in the December 19 report apply to it unchanged. [evidence/24](evidence/24-node1-chat-test-developer-role.txt)
- **Codex completed a shell command on both launches.** On December 19 the [GPU-count command on Lambda](../kimi-k31-pro-8x-b300/evidence/26-proxy-codex-tool-call-test.txt) failed at approval. Here Codex ran `wc -l words.txt` on the Mac in a read-only sandbox with approvals set to `never`. It answered "3" both times. The model, command, host and approval settings changed. I did not retest stock Kimi with this setup. [evidence/25](evidence/25-node1-codex-reply-and-tool-call.txt), [evidence/28](evidence/28-node1-codex-via-connect-script.txt), [evidence/51](evidence/51-launch2-chat-and-codex-test.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt)
- **Codex reported 165,869 tokens for a one-word reply.** At a local listener, a 752,220-byte request included 31 tool definitions. They serialized to 733,579 characters, 714,327 of them under MCP. Nine connected-app namespaces accounted for 649,074 characters. With apps and memories disabled together I measured 40,484 bytes and eight tools. For the separate line-count test, Codex reported 175,598 tokens before that change and 10,627 afterward. The corresponding server prompt-counter increases were 353,585 and 34,928. An earlier run used 181,705 tokens. These were separate requests, so I cannot isolate a single setting’s effect. [evidence/25](evidence/25-node1-codex-reply-and-tool-call.txt), [evidence/28](evidence/28-node1-codex-via-connect-script.txt), [evidence/29](evidence/29-codex-request-capture.txt), [evidence/30](evidence/30-codex-request-tools-by-server.txt), [evidence/31](evidence/31-codex-request-after-apps-off.txt)
- **The server rejected two other model names.** The log shows HTTP 404 for `gpt-6-luna` and `gpt-6.1-terra`. The local capture identifies a memory-writing request for the former. I did not capture a request for the latter. The [December 19 excerpt](../kimi-k31-pro-8x-b300/evidence/24-server-request-counts.txt) lacks model names for its 404s, so a shared cause remains a hypothesis. [evidence/27](evidence/27-node1-404-model-names.txt), [evidence/29](evidence/29-codex-request-capture.txt)
- **The file reads are visible in local logs.** All three second-launch sessions recorded commands to read a personal instructions file. The interactive session also requested three imports. Its metadata names the Kimi provider. The second test stopped early. I saw a successful file read, but did not capture the outgoing bodies to determine which contents reached the node. [evidence/52](evidence/52-launch2-codex-agents-file.txt), [evidence/55](evidence/55-launch2-codex-session-reads.txt), [evidence/70](evidence/70-launch2-third-session-model-and-provider.txt)
- **Log checks cannot rule out disclosure.** The server had no request-logging flag. The [proxy](node/kimi_proxy.py) logs the method, request path (which can include a query), status and sometimes a rewrite or error note. I searched both logs for two private headings and `words.txt`. I also checked the server log for `single word ready`. Even the test strings returned zero hits. [evidence/53](evidence/53-launch2-load-times-gpu-memory.txt), [evidence/54](evidence/54-launch2-node-log-search.txt), [evidence/69](evidence/69-node1-cache-drop-and-recheck-start.txt)

## Cost and shutdown

| Item | Basis | Estimate |
|---|---|---|
| First node | 96 min 9 s at $71.1701/hr | $114.05 |
| Second node | 93 min 1 s at $71.3342/hr | $110.59 |
| Storage | about 7.1 hours of EBS and S3 | roughly $3 |
| **Total** | | **about $228** |

- I used EC2 launch time through the termination request and held the starting rate fixed for each run. The price history shows a change at 21:00 during the first run. These calculations do not model the actual billing intervals. [evidence/18](evidence/18-node1-launch-activity.txt), [evidence/35](evidence/35-shutdown1-state-check.txt), [evidence/43](evidence/43-launch2-scaling-activity.txt), [evidence/57](evidence/57-cost-explorer-and-spot-history.txt), [evidence/58](evidence/58-shutdown2-node-sh-down.txt)
- I used $0.08 per GB-month for gp3 and $0.023 per GB-month for S3 from [evidence/08](evidence/08-aws-p6-b300-network-storage.txt). To reconstruct the rough estimate, assume $0.005 per additional IOPS-month and $0.04 per additional MiB/s-month. I did not verify those two rates for this run. That gives $136 for 1,700 GiB, $25 for 5,000 extra IOPS, $75 for 1,875 extra MiB/s and about $36 for 1,561 GB in S3 per month. Prorating $272 over 7.1 hours of a 30-day month gives about $2.68. This approximates storage as full for the entire interval.
- I set no custom spot price ceiling or shutdown timer. Each node ran until I stopped it.

On December 21 I scaled the group to zero with [node.sh](node.sh) and destroyed both stacks at 02:46:38 UTC, including the volume and bucket. The regional sweep found no active project stacks, live instances, volumes, snapshots, project buckets, VPCs, scaling groups, launch templates, key pairs, open spot requests, project roles or Elastic IPs. I deleted the one remaining empty log group by hand. The sweep did not inspect the pre-existing CDK staging bucket for uploaded assets. [evidence/58](evidence/58-shutdown2-node-sh-down.txt), [evidence/60](evidence/60-shutdown2-terminated.txt), [evidence/62](evidence/62-shutdown2-spot-request-closed.txt), [evidence/63](evidence/63-teardown-destroy-all.txt), [evidence/64](evidence/64-teardown-sweep.txt), [evidence/65](evidence/65-teardown-leftover-log-group.txt), [evidence/66](evidence/66-teardown-log-group-deleted.txt)

## What this does not show

- **Anything about the model's answers.** I did not evaluate quality, refusal behaviour, or any claim on the model card.
- **Throughput under load, time to first token, streaming, long context.** One client made one timed chat request per launch.
- **Recovery from a spot interruption.** None happened.
- **A controlled comparison of EBS and local NVMe.** See the reading note under the result table.
- **The S3 restart path, or a launch in another zone.**
- **The billed cost.**
- **Repeatability.** Two launches, in one zone, about five hours apart.
- **`node.sh up`.** Never run.

## Verifying this report

- [evidence/](evidence/) contains 72 records from the session transcript. Three are follow-up checks made while writing or reviewing the report ([evidence/67](evidence/67-hub-metadata-refetched.txt), [evidence/71](evidence/71-dec20-codex-sessions-app-calls-and-memory-helper.txt), [evidence/72](evidence/72-card-line-and-full-encoding-diff.txt)). The other 69 cover setup, the two launches and teardown. Each record identifies a tool call and its time. [Record 48](evidence/48-launch2-load-progress-0052.txt) links a background log read to the earlier command that produced it.
- The titles describe the checks. Angle brackets mark substitutions for identifiers, private paths and prompt text. Omission notices mark removed sections, including unrelated billing and configuration data. Some files also flag trimmed trailing whitespace. The commands illustrate the measurements and contain placeholders. Local timestamps in the captures use UTC−7.
- Codex rebuilt the branch for publication to exclude private drafts. The Git history preserves script revisions and groups the reviewed records by stage. It does not independently establish when the captures were made. This report has no external timestamps or signed evidence manifest.
- The teardown records cover the original nodes and both weight copies. The pinned model card, license and [file manifest](node/manifest.json) remain available for comparison.
- The full session transcript stays private.

## Review

The repository’s source verifier, URL auditor and adversarial reviewer examined the first draft. The notes record the [initial findings](notes.md#14-review-2026-12-21) and the [publication review](notes.md#15-publication-review-2026-12-22).

- The follow-up checked the corrections against the captures, scripts and December 19 report. It caught additional private details, distinctions between local captures and remote requests, and unsupported conclusions about cache use and interruption recovery.
- The URL audit separates the original run from later checks. Codex also checked the pinned card and license against the publisher’s text and all 140 manifest entries against the Hub metadata.
- The script defects remain documented above. The review involved no new deployment or live interruption test.

## Files

- [notes.md](notes.md) covers the timeline, measurements and review.
- [evidence/](evidence/) contains the 72 redacted records.
- [infra/](infra/) -- the CDK app: storage stack and compute stack
- [node/](node/) -- boot script, checksum verifier, file manifest, and the role proxy
- [connect.sh](connect.sh), [node.sh](node.sh) -- open the tunnel or manage a provisioned node
- [session-urls.md](session-urls.md) lists the sources used during the run and review.
