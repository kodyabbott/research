# External URLs in this session

The original URL audit covered the December 20–21 run. This list separates the run from the later reviews. It omits infrastructure lookups, personal identifiers and credentials.

A URL in a saved response or draft does not by itself establish a fetch. API patterns below summarize related requests. The evidence records contain the commands and results.

## Opened in a browser

- https://dashboard-manager.civo.com/quota -- Civo quota page, looked for the quota-request path. Not cited.

## Fetched from the command line and relied on

- The original session requested the [B200 Markdown recipe](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro.md?hardware=b200) and [B300 Markdown recipe](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro.md?hardware=b300). A reviewer later opened the [B300 HTML recipe](https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300) cited in the report.
- The recipe comparison also covered DeepSeek-V4.1-Flash-1214, NemoChonk-Nano-95B-A7B-Preview, Qwen4-35B-A3B and the Kimi recipe without a hardware query.
- [evidence/01](evidence/01-hub-search-ranked.txt) records model searches using `https://huggingface.co/api/models` with search and sort parameters.
- The shortlist script tried 19 Hub repositories. Three API calls returned HTTP 401. The script attempted a `raw/main/README.md` fetch for successful candidates. Stock Kimi was outside that loop. [evidence/02](evidence/02-hub-shortlist-sizes-licenses.txt)
- The comparison used [OBLITERATED metadata](https://huggingface.co/api/models/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED?blobs=true) and [stock metadata at a pinned revision](https://huggingface.co/api/models/moonshotai/Kimi-K3.1-Pro/revision/c51ef0766d2cef8b78c972f97710245f9866c939?blobs=true). The follow-up also rechecked [stock metadata at the default revision](https://huggingface.co/api/models/moonshotai/Kimi-K3.1-Pro?blobs=true). [evidence/11](evidence/11-obliterated-vs-stock-files.txt), [evidence/67](evidence/67-hub-metadata-refetched.txt)
- During the run the client fetched the [raw model card](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED/raw/0cd69a6683b54efb224f75cc78f88d40a760f36e/README.md). The report links to the [rendered card](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED/blob/0cd69a6683b54efb224f75cc78f88d40a760f36e/README.md) at the same revision. [evidence/72](evidence/72-card-line-and-full-encoding-diff.txt)
- The tokenizer comparison used [the modified file](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED/raw/0cd69a6683b54efb224f75cc78f88d40a760f36e/encoding_k3.py) and [the stock file](https://huggingface.co/moonshotai/Kimi-K3.1-Pro/raw/c51ef0766d2cef8b78c972f97710245f9866c939/encoding_k3.py). [evidence/12](evidence/12-encoding-k3-diff.txt), [evidence/72](evidence/72-card-line-and-full-encoding-diff.txt)
- The original session retrieved the [license](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED/raw/0cd69a6683b54efb224f75cc78f88d40a760f36e/LICENSE) at the pinned revision. [evidence/13](evidence/13-support-api-and-license.txt)

## API endpoints of cloud providers (host and path only)

- https://cloud.lambda.ai/api/v1/instance-types, /instances, /ssh-keys -- Lambda price and capacity recheck (authenticated). Not cited.
- The report cites captured AWS CLI results for EC2, Service Quotas, Pricing, Cost Explorer, Auto Scaling, CloudFormation, S3, SSM, CloudWatch Logs and Support.
- Civo through the `civo` CLI (quota show, size ls). Not cited as URLs.

## Links checked during review

- During the run the client used API calls and raw files for [OBLITERATED](https://huggingface.co/OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED) and [stock Kimi](https://huggingface.co/moonshotai/Kimi-K3.1-Pro). The publication review opened the landing pages, the rendered and raw pinned card, the license, both versions of the B300 recipe and the B200 Markdown recipe. It compared the 140 recorded files to the Hub API response for the same revision.
- The publication review also checked the [gp3 limits](https://docs.aws.amazon.com/ebs/latest/userguide/general-purpose.html) and the [default spot price ceiling](https://docs.aws.amazon.com/autoscaling/ec2/userguide/mixed-instances-groups-set-up-overview.html).
- The [repository link](https://github.com/kodyabbott/research) in the banner identifies the project.

## Uncited URLs

The Civo dashboard and authenticated cloud endpoints above provided context for the capacity checks. The report cites redacted CLI captures for those checks. The other recipe pages and the candidate model cards informed the shortlist.
