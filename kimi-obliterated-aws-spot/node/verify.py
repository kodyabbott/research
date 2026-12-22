#!/usr/bin/env python3
"""Check a downloaded model directory against manifest.json.

Large files are checked by SHA-256 (the Hub's LFS digest). Small files are
checked by Git blob id, which is what the Hub reports for them. Exits non-zero
on any mismatch or missing file.

Usage: verify.py MODEL_DIR MANIFEST [WORKERS]
"""
import hashlib, json, os, sys
from concurrent.futures import ThreadPoolExecutor

def digest(path, entry):
    size = os.path.getsize(path)
    if "sha256" in entry:
        h = hashlib.sha256()
    else:
        h = hashlib.sha1()
        h.update(b"blob %d\0" % size)
    with open(path, "rb", buffering=0) as f:
        while True:
            b = f.read(16 * 1024 * 1024)
            if not b:
                break
            h.update(b)
    return h.hexdigest()

def check(root, entry):
    path = os.path.join(root, entry["path"])
    if not os.path.isfile(path):
        return entry["path"], "MISSING"
    if entry.get("size") is not None and os.path.getsize(path) != entry["size"]:
        return entry["path"], "SIZE"
    want = entry.get("sha256") or entry.get("git_blob")
    return entry["path"], "OK" if digest(path, entry) == want else "HASH"

def main():
    root, manifest = sys.argv[1], json.load(open(sys.argv[2]))
    workers = int(sys.argv[3]) if len(sys.argv) > 3 else 32
    with ThreadPoolExecutor(workers) as ex:
        results = list(ex.map(lambda e: check(root, e), manifest["files"]))
    bad = [(p, r) for p, r in results if r != "OK"]
    for p, r in bad:
        print(r, p)
    print(f"{len(results) - len(bad)}/{len(results)} files match {manifest['repo']}@{manifest['revision'][:12]}")
    sys.exit(1 if bad else 0)

if __name__ == "__main__":
    main()
