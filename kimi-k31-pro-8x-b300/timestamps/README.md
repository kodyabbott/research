# Timestamps

`manifest.txt` names one Git commit of this repository, its tree hashes, the SHA-256 of `../SHA256SUMS`, and the SHA-256 of the private evidence archive. Two independent RFC 3161 timestamp authorities signed the SHA-256 of that manifest on 2026-12-19 at 17:24:18 GMT.

| File | What it is |
|---|---|
| `manifest.txt` | The statement that was timestamped |
| `manifest.tsq` | The timestamp request (contains only the manifest's hash) |
| `manifest.digicert.tsr` | Token from DigiCert's timestamp authority, `http://timestamp.digicert.com` |
| `manifest.freetsa.tsr` | Token from FreeTSA, `https://freetsa.org/tsr` |
| `freetsa-cacert.pem`, `freetsa-tsa.crt` | FreeTSA's published certificates, fetched the same day |

## Check them

```bash
openssl ts -verify -data manifest.txt -in manifest.digicert.tsr -CAfile /etc/ssl/cert.pem
openssl ts -verify -data manifest.txt -in manifest.freetsa.tsr -CAfile freetsa-cacert.pem -untrusted freetsa-tsa.crt
openssl ts -reply -in manifest.digicert.tsr -text
```

Both verifications returned `Verification: OK` when the tokens were issued, and changing one byte of `manifest.txt` returned `Verification: FAILED`. `/etc/ssl/cert.pem` is the macOS system trust store; on other systems use that system's CA bundle.

Then confirm the manifest matches the repository:

```bash
git cat-file -t 7d0596505061c3e1b92ab5f824f09000d3e0362f     # the commit exists
git rev-parse 7d0596505061c3e1b92ab5f824f09000d3e0362f^{tree}   # equals the tree hash in manifest.txt
git checkout 7d0596505061c3e1b92ab5f824f09000d3e0362f -- . && cd .. && shasum -a 256 -c SHA256SUMS
```

## What this proves, and what it does not

- **Proves:** the commit, every file listed in `SHA256SUMS`, and the private archive existed in exactly this form no later than the token time. If the branch is rewritten later, the commit hash changes and no longer matches the manifest.
- **Does not prove:** that the events described happened, who wrote the files, or that nothing existed earlier. The tokens attest to time only.
- **Weakest link:** the FreeTSA token verifies against certificates FreeTSA itself publishes. The DigiCert token chains to a root already in the system trust store.
- **This folder is not covered by `SHA256SUMS`,** since the tokens were created after the commit they describe.
