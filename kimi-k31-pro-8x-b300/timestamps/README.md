# Timestamps

Each manifest names one Git commit of this repository, its tree hashes, and the SHA-256 of the checksum files. Two independent RFC 3161 timestamp authorities signed the SHA-256 of each manifest.

| Manifest | Commit it names | Token time (GMT) | What that commit is |
|---|---|---|---|
| `manifest-2.txt` | `53e941cdbf29b37cce9766274bb8508e701a821b` | 2026-12-19 17:28:15 | The report after review corrections. **This is the one to check.** |
| `manifest-1.txt` | `7d0596505061c3e1b92ab5f824f09000d3e0362f` | 2026-12-19 17:24:18 | The first draft, kept because it was stamped first. |

For each manifest there is a request (`.tsq`, which contains only the manifest's hash), a token from DigiCert's timestamp authority at `http://timestamp.digicert.com` (`.digicert.tsr`), and a token from FreeTSA at `https://freetsa.org/tsr` (`.freetsa.tsr`).

Certificates saved alongside:

- `digicert-chain-from-token.pem` -- the certificates DigiCert embedded in its token
- `freetsa-cacert.pem`, `freetsa-tsa.crt` -- FreeTSA's published certificates, fetched the same day

## Check the tokens

```bash
openssl ts -verify -data manifest-2.txt -in manifest-2.digicert.tsr -CAfile /etc/ssl/cert.pem
openssl ts -verify -data manifest-2.txt -in manifest-2.freetsa.tsr -CAfile freetsa-cacert.pem -untrusted freetsa-tsa.crt
openssl ts -reply -in manifest-2.digicert.tsr -text
```

All four tokens returned `Verification: OK` when issued, and changing one byte of a manifest returned `Verification: FAILED`. `/etc/ssl/cert.pem` is the macOS system trust store; on other systems use that system's CA bundle.

## Check the manifest against the repository

Run from the repository root. This uses a separate worktree, so it does not touch your checkout.

```bash
git rev-parse 53e941cdbf29b37cce9766274bb8508e701a821b^{tree}
git worktree add --detach /tmp/kimi-verify 53e941cdbf29b37cce9766274bb8508e701a821b
(cd /tmp/kimi-verify/kimi-k31-pro-8x-b300 && shasum -a 256 SHA256SUMS && shasum -a 256 -c SHA256SUMS)
git worktree remove /tmp/kimi-verify
```

The first command must print the whole-repo tree hash in `manifest-2.txt`. The `shasum` of `SHA256SUMS` must equal the value in the manifest, and all 47 files must report `OK`. I ran this once after stamping and it passed.

## What this proves, and what it does not

- **Proves:** the named commit, every file listed in its `SHA256SUMS`, and the salted commitments in `PRIVATE-COMMITMENTS.txt` existed in exactly this form no later than the token time.
- **Survives a rewritten history only as evidence of it.** If the branch is rebased, squashed, or amended, the commit hash changes and no longer matches the manifest. The stamped commit must stay reachable for the check above to work.
- **Does not prove:** that the events described happened, who wrote the files, or that nothing existed earlier. The tokens attest to time only.
- **Weakest link:** the FreeTSA tokens verify against certificates FreeTSA itself publishes. The DigiCert tokens chain to a root already in the system trust store.
- **This folder is not covered by `SHA256SUMS`,** since the tokens are created after the commit they describe.
