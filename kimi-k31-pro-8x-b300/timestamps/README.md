# Timestamps

Each manifest names one Git commit of this repository, its tree hashes, and the SHA-256 of the checksum files. Two independent RFC 3161 timestamp authorities signed the SHA-256 of each manifest.

| Manifest | Commit it names | Token time (GMT) | What that commit is |
|---|---|---|---|
| `manifest-3.txt` | `c2b77db92acc9b5ed19b6adc9551d66a13f4724a` | 2026-12-19 18:04:12 | The report after the three review agents' findings were fixed. **This is the one to check.** |
| `manifest-2.txt` | `53e941cdbf29b37cce9766274bb8508e701a821b` | 2026-12-19 17:28:15 | The version the review agents examined. |
| `manifest-1.txt` | `7d0596505061c3e1b92ab5f824f09000d3e0362f` | 2026-12-19 17:24:18 | The first draft. |

The session these files describe ended at 08:53 GMT the same day, so the earliest token is about 8.5 hours later.

For each manifest there is a request (`.tsq`: the manifest's hash, a random nonce, and a flag asking for the signer's certificate), a token from DigiCert's timestamp authority at `http://timestamp.digicert.com` (`.digicert.tsr`), and a token from FreeTSA at `https://freetsa.org/tsr` (`.freetsa.tsr`).

Certificates saved alongside:

- `digicert-chain-from-token.pem` -- the certificates DigiCert embedded in its token
- `freetsa-cacert.pem`, `freetsa-tsa.crt` -- FreeTSA's certificates, fetched from `https://freetsa.org/files/` the same day

## Check the tokens

```bash
openssl ts -verify -data manifest-3.txt -in manifest-3.digicert.tsr -CAfile /etc/ssl/cert.pem -untrusted digicert-chain-from-token.pem
openssl ts -verify -data manifest-3.txt -in manifest-3.freetsa.tsr -CAfile freetsa-cacert.pem -untrusted freetsa-tsa.crt
openssl ts -reply -in manifest-3.digicert.tsr -text
```

- **OpenSSL version matters.** All six tokens return `Verification: OK` with OpenSSL 4.1.1. With the LibreSSL 3.3.6 that ships as `/usr/bin/openssl` on macOS, the DigiCert command passes as written, but the FreeTSA command fails with a signing-certificate error. Use OpenSSL 3 or later for the FreeTSA tokens.
- **`/etc/ssl/cert.pem`** is a bundle of root certificates that ships with macOS. On other systems, use that system's CA bundle.
- **Changing one byte** of a manifest returns `Verification: FAILED`.
- **The FreeTSA check is circular as shipped,** because it trusts certificates stored in this folder. To break the circle, download the two files from FreeTSA yourself and compare SHA-256 fingerprints with `openssl x509 -noout -fingerprint -sha256 -in FILE`:
  - `freetsa-cacert.pem`: `A6:37:9E:7C:EC:C0:5F:AA:3C:BF:07:60:13:D7:45:E3:27:BB:BA:A3:8C:0B:9A:F2:24:69:D4:70:1D:18:AA:BC`
  - `freetsa-tsa.crt`: `32:E8:41:A9:5C:C1:16:41:01:FF:DE:41:29:8E:F2:FC:75:C1:C4:37:2E:F0:95:E8:8A:6B:BD:47:DF:B1:91:FC`

## Check the manifest against the repository

Run from the repository root. This uses a separate worktree, so it does not touch your checkout.

```bash
git rev-parse 'c2b77db92acc9b5ed19b6adc9551d66a13f4724a^{tree}'
git worktree add --detach /tmp/kimi-verify c2b77db92acc9b5ed19b6adc9551d66a13f4724a
(cd /tmp/kimi-verify/kimi-k31-pro-8x-b300 && shasum -a 256 SHA256SUMS && shasum -a 256 -c SHA256SUMS)
git worktree remove /tmp/kimi-verify
```

The first command must print the whole-repo tree hash in `manifest-3.txt`. The `shasum` of `SHA256SUMS` must equal the value in the manifest, and all 51 files must report `OK`. I ran exactly these commands after stamping and they passed.

Git commit and tree IDs are SHA-1. The stronger binding is the SHA-256 of `SHA256SUMS`, which in turn lists a SHA-256 for each file.

## What this proves, and what it does not

- **Proves:** the named commit, every file listed in its `SHA256SUMS`, and the salted commitments in `PRIVATE-COMMITMENTS.txt` existed in exactly this form no later than the token time.
- **Does not prove:** that the events described happened, who wrote the files, or that nothing existed earlier. The tokens attest to time only.
- **Rewritten history.** If the branch is rebased, squashed, or amended, the commit hashes change and no longer match the manifests. The three stamped commits are tagged `kimi-k31-stamped-1`, `-2` and `-3` so they stay reachable; the tags must be pushed along with the branch, and the branch merged with a merge commit.
- **Weakest link:** the FreeTSA tokens, for the reason above. The DigiCert tokens chain to a root in the system bundle.
- **This folder is not covered by `SHA256SUMS`,** since the tokens are created after the commit they describe.

## The first manifest's private digest

`manifest-1.txt` includes a SHA-256 labelled "private bundle". It was the digest of a single archive holding the full session transcripts. Those transcripts contain unrelated personal material and could never be published, so I replaced that scheme with the per-file commitments in `PRIVATE-COMMITMENTS.txt` and deleted the archive. That digest can no longer be opened by anyone, including me. It is left in place because the manifest was already timestamped.
