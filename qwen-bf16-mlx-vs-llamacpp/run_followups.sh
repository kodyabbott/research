#!/bin/zsh
# Follow-ups: 27B BF16 without the MTP layer, and Q8_0 / Q4_K_M quantized from Qwen's BF16.
# 27B quants come from the MTP-included BF16 so they match the layout of Ollama's Q8_0.
cd "${0:A:h}"
Q=~/Documents/Codex/model-cache/qwen-official
G=$Q/gguf
OUT=runs/llamacpp-0.8.0
BENCH=(-ngl 99 -fa 1 -r 5 -o json)

log() { echo "$(date '+%F %T') $*"; }

log "convert 27B --no-mtp"
$Q/convert-venv/bin/python $Q/llama.cpp-v0.8.0/convert_hf_to_gguf.py $Q/hf/Qwen3.8-27B \
  --outtype bf16 --no-mtp --outfile $G/Qwen3.8-27B-BF16-nomtp.gguf > runs/convert-Qwen3.8-27B-nomtp.log 2>&1
log "... exit $?"

log "bench 27B BF16 no-mtp"
llama-bench -m $G/Qwen3.8-27B-BF16-nomtp.gguf $BENCH -p 512,4096 -n 0 \
  > $OUT/qwen3.8-27b-bf16-nomtp-pp.json 2> $OUT/qwen3.8-27b-bf16-nomtp-pp.log < /dev/null
log "... pp exit $?"
llama-bench -m $G/Qwen3.8-27B-BF16-nomtp.gguf $BENCH -p 0 -n 128 -d 0,512,4096 \
  > $OUT/qwen3.8-27b-bf16-nomtp-tg.json 2> $OUT/qwen3.8-27b-bf16-nomtp-tg.log < /dev/null
log "... exit $?"

for src in Qwen3-Coder-30B-A3B-Instruct Qwen3.8-27B; do
  for q in Q8_0 Q4_K_M; do
    s=$(echo $src | tr 'A-Z' 'a-z')-$(echo $q | tr 'A-Z' 'a-z')-self
    log "quantize $src $q"
    llama-quantize $G/$src-BF16.gguf $G/$src-$q.gguf $q > runs/quantize-$s.log 2>&1
    log "... exit $?"
    log "bench $s"
    llama-bench -m $G/$src-$q.gguf $BENCH -p 512,4096 -n 128 > $OUT/$s.json 2> $OUT/$s.log < /dev/null
    log "... exit $?"
  done
done
# Redacts home paths in every run file, including earlier runs (idempotent).
sed -i '' "s#$HOME#/Users/<user>#g" runs/*.log $OUT/*.json $OUT/*.log
log "all done"
