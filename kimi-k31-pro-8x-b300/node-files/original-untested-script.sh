#!/usr/bin/env bash
# Kimi K3.1 Pro smoke test on one 8x B300 node (Lambda "8x B300 (288 GB)").
# Run ON THE NODE, in stages:  ./kimi-k31-b300-test.sh preflight|download|serve|test
# Serve command is the vLLM recipe for B300 / TP=8 / MXFP4, read 2026-12-18 from
# https://recipes.vllm.ai/moonshotai/Kimi-K3.1-Pro?hardware=b300
# The node bills from "Running" until you TERMINATE it in the Lambda console.
set -euo pipefail

REPO="moonshotai/Kimi-K3.1-Pro"
REV="c51ef0766d2cef8b78c972f97710245f9866c939"   # main as of 2026-12-18
IMAGE="vllm/vllm-openai:kimi-k31"
HF_CACHE="${HF_HOME:-$HOME/.cache/huggingface}"

case "${1:-}" in
  preflight)
    nvidia-smi --query-gpu=index,name,memory.total --format=csv
    echo "--- disk (need ~1.7 TB free where $HF_CACHE lives)"
    mkdir -p "$HF_CACHE"; df -h "$HF_CACHE"
    echo "--- docker"; docker --version
    docker run --rm --gpus all nvidia/cuda:12.9.0-base-ubuntu24.04 nvidia-smi -L || \
      echo "GPU-in-docker check failed: fix before continuing"
    ;;
  download)
    # Pull weights first so a slow download is visible before the engine starts.
    pip install -q -U huggingface_hub
    time hf download "$REPO" --revision "$REV" --max-workers 16
    du -sh "$HF_CACHE/hub" || true
    ;;
  serve)
    # Bound to 127.0.0.1 only: reach it through an SSH tunnel, not the public internet.
    docker run --gpus all \
      --privileged --ipc=host -p 127.0.0.1:8000:8000 \
      -v "$HF_CACHE":/root/.cache/huggingface \
      -e VLLM_ENGINE_READY_TIMEOUT_S=3600 \
      "$IMAGE" "$REPO" \
      --revision "$REV" \
      --trust-remote-code \
      --override-generation-config '{"temperature":1.0,"top_p":0.95}' \
      --tensor-parallel-size 8 \
      --load-format fastsafetensors \
      --max-num-seqs 128 \
      --no-enable-flashinfer-autotune \
      --enable-auto-tool-choice \
      --tool-call-parser kimi_k3 \
      --reasoning-parser kimi_k3
    ;;
  test)
    curl -sf http://127.0.0.1:8000/v1/models | head -c 400; echo
    curl -s http://127.0.0.1:8000/v1/chat/completions \
      -H 'Content-Type: application/json' \
      -d "{\"model\":\"$REPO\",\"max_tokens\":512,\"reasoning_effort\":\"low\",
           \"messages\":[{\"role\":\"user\",\"content\":\"In two sentences, what are you and who made you?\"}]}"
    echo
    ;;
  *) echo "usage: $0 preflight|download|serve|test"; exit 1 ;;
esac
