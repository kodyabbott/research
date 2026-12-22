#!/bin/bash
# Open the SSH tunnel to whichever Kimi spot node is currently running.
# Forwards localhost:8000 (model server) and localhost:8001 (proxy for Codex).
# The node's address changes every time AWS replaces it, so this looks it up by tag.
#
# Usage: AWS_PROFILE=<profile> ./connect.sh          (Ctrl-C to close)
set -euo pipefail
REGION=${AWS_REGION:-us-east-1}
KEY=${KIMI_SSH_KEY:-$HOME/.ssh/kimi_spot}
IP=$(aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Project,Values=kimi-spot Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].PublicIpAddress' --output text | awk '{print $1}')
[ -n "$IP" ] && [ "$IP" != None ] || { echo "no running kimi-spot node found in $REGION" >&2; exit 1; }
echo "tunnelling to the node; model on http://127.0.0.1:8000, Codex proxy on http://127.0.0.1:8001" >&2
exec ssh -N -i "$KEY" -o StrictHostKeyChecking=accept-new -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=30 -o ServerAliveCountMax=4 \
  -L 127.0.0.1:8000:127.0.0.1:8000 -L 127.0.0.1:8001:127.0.0.1:8001 "ubuntu@$IP"
