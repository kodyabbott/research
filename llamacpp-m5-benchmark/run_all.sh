#!/bin/zsh
# llama-bench throughput pass over every on-disk GGUF that loads in brew llama.cpp.
# Usage: ./run_all.sh   (writes runs/<name>.json and runs/<name>.log)
cd "${0:A:h}"
CACHE=~/Documents/Codex/model-cache
grep -v '^#' models.tsv | while IFS=$'\t' read -r name kind rel; do
  echo "$(date '+%F %T') start $name"
  llama-bench -m "$CACHE/$rel" -ngl 99 -fa 1 -p 512,4096 -n 128 -r 5 -o json \
    > "runs/$name.json" 2> "runs/$name.log" < /dev/null
  rc=$?
  if (( rc == 0 )); then echo "$(date '+%F %T') done  $name"; else echo "$(date '+%F %T') FAIL  $name (exit $rc)"; fi
done
