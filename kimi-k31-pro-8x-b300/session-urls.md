# External URLs in this session

Built from the url-auditor agent's pass over the session transcripts on 2026-12-19, then filtered for privacy. The session also covered unrelated personal tasks; 195 URLs from mail, retailers and account consoles were excluded and are not listed. 44 more were infrastructure (localhost, package mirrors, badges).

## Opened in a browser and relied on

- https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300 -- serve command, B300 flags, memory figure
- https://www.civo.com/pricing -- Civo 8x B300 list price
- https://www.latitude.sh/pricing -- Latitude.sh 8x B300 list price
- https://www.hyperstack.cloud/gpu-pricing -- Hyperstack B300 list price

## Fetched from the command line and relied on

- https://huggingface.co/api/models/moonshotai/Kimi-K3.1-Pro?blobs=true -- file count, sizes, commit (the model page itself was not opened; the README links it for readers)
- The same Hub API call for eight other repos sized for comparison: moonshotai/Kimi-K2.7-Code, deepseek-ai/DeepSeek-V4.1-Flash-1214, deepseek-ai/DeepSeek-V4-Pro-0813, zai-org/GLM-5.3, zai-org/GLM-5.3-Flash, MiniMaxAI/MiniMax-M3.1-Flash, Qwen/Qwen3.8-2.4T-A95B-FP8, tencent/Hy3-FP8
- https://huggingface.co/moonshotai/Kimi-K3.1-Pro/raw/main/README.md -- model card text, which links the vLLM recipe
- https://cloud.lambda.ai/api/v1/instance-types, /instances, /instance-operations/launch, /instance-operations/terminate, /ssh-keys, /account -- price, capacity, timestamps (authenticated)
- https://cloud.lambda.ai/api/v1/openapi.json -- endpoint list
- http://timestamp.digicert.com and https://freetsa.org/tsr -- RFC 3161 timestamp requests
- https://freetsa.org/files/cacert.pem and https://freetsa.org/files/tsa.crt -- FreeTSA certificates

## No web source

The AWS and Civo figures come from their command-line tools and APIs, not from web pages, apart from Civo's list price above. See evidence/02 to 08, 29, 30, 34 and 39.

## Fetched by the review agents, not during the session

- https://docs.vllm.ai/en/latest/configuration/engine_args.html -- default for `--gpu-memory-utilization`, cited in notes.md 4.7

## Opened but not relied on

- https://docs.sglang.io/cookbook/autoregressive/Moonshotai/Kimi-K3.1-Pro -- alternative serving guide
- Raw model cards for the comparison repos, and https://huggingface.co/api/organizations/tencent/overview

## Surfaced by search, never opened

109 URLs across 59 hosts appeared only in web-search results and were not opened. They are GPU price trackers, model benchmark roundups, provider documentation mirrors, and company-background pages. Their figures conflicted with each other and none is used in this report.
