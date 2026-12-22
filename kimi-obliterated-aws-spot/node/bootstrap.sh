#!/bin/bash
# Kimi K3.1 Pro OBLITERATED on one 8x B300 spot node.
#
# Run as root. Every step is safe to repeat.
#   bootstrap.sh disks     put the instance-store NVMe at /data
#   bootstrap.sh attach    attach and mount the EBS weights volume at /ebs (best effort)
#   bootstrap.sh fetch     get verified weights: EBS, else S3, else Hugging Face
#   bootstrap.sh serve     start the vLLM container on 127.0.0.1:8000 and the role proxy on 127.0.0.1:8001
#   bootstrap.sh persist   copy weights to EBS and S3 if they are not there yet
#   bootstrap.sh all       assets, disks, attach, fetch, serve, persist
#
# Codex talks to port 8001. The proxy there renames the "developer" message
# role to "system", which this model's chat template requires.
#
# /opt/kimi/env is written by the instance's user data: BUCKET, VOLUME_ID, AWS_DEFAULT_REGION.
set -euo pipefail
export HOME=${HOME:-/root}   # unset when run from instance user data; the AWS CLI needs it
. /opt/kimi/env
export AWS_DEFAULT_REGION

REPO=OBLITERATUS/Kimi-K3.1-Pro-OBLITERATED
REV=0cd69a6683b54efb224f75cc78f88d40a760f36e
NAME=kimi-k31-obliterated
# The image that served stock Kimi K3.1 Pro on 2026-12-19 (tag vllm/vllm-openai:kimi-k31).
IMAGE=vllm/vllm-openai@sha256:904520f3fefc32414abcedf6ba8dadc9c5978db1bcdaf40f58d6b9036ef30a99
DATA=/data
EBS=/ebs
LOCAL_DIR=$DATA/models/$NAME
EBS_DIR=$EBS/models/$NAME
S3_PREFIX=s3://$BUCKET/weights/$NAME/$REV
MARK=.verified-$REV
HERE=/opt/kimi

log() { echo "[$(date -u +%H:%M:%SZ)] $*"; }

s3_tuning() {
  aws configure set default.s3.preferred_transfer_client crt
  aws configure set default.s3.target_bandwidth 50Gb/s 2>/dev/null || true
}

assets() {  # helper files live beside this script in the bucket's boot/ prefix
  [ -f $HERE/verify.py ] && [ -f $HERE/manifest.json ] && [ -f $HERE/kimi_proxy.py ] && return 0
  aws s3 sync "s3://$BUCKET/boot/" $HERE/ --exclude env --only-show-errors
}

disks() {
  if mountpoint -q $DATA; then log "disks: $DATA already mounted"; return; fi
  # The AMI mounts instance store at /opt/dlami/nvme during boot; give it time
  # before deciding it is absent and building an array ourselves.
  for _ in $(seq 1 24); do mountpoint -q /opt/dlami/nvme && break; sleep 5; done
  if mountpoint -q /opt/dlami/nvme; then
    log "disks: the AMI already mounted instance store at /opt/dlami/nvme; using it"
    mkdir -p /opt/dlami/nvme/kimi && ln -sfn /opt/dlami/nvme/kimi $DATA
    return
  fi
  mapfile -t devs < <(lsblk -dn -o NAME,MODEL | awk '/Instance Storage/{print "/dev/"$1}')
  [ "${#devs[@]}" -gt 0 ] || { log "disks: no instance-store NVMe found"; exit 1; }
  log "disks: RAID0 over ${#devs[@]} instance-store devices"
  command -v mdadm >/dev/null || { apt-get update -q && apt-get install -y -q mdadm; }
  mdadm --create /dev/md0 --level=0 --raid-devices=${#devs[@]} "${devs[@]}" --run
  mkfs.xfs -q -f /dev/md0
  mkdir -p $DATA && mount -o noatime /dev/md0 $DATA
}

attach() {
  if mountpoint -q $EBS; then log "attach: $EBS already mounted"; return 0; fi
  local tok iid dev
  tok=$(curl -s -X PUT -H "X-aws-ec2-metadata-token-ttl-seconds: 300" http://169.254.169.254/latest/api/token)
  iid=$(curl -s -H "X-aws-ec2-metadata-token: $tok" http://169.254.169.254/latest/meta-data/instance-id)
  dev=/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${VOLUME_ID/-/}
  if [ ! -e "$dev" ]; then
    # After a spot interruption the volume stays attached to the old node until
    # that node is gone, so keep trying for about five minutes before giving up.
    local ok=0
    for _ in $(seq 1 30); do
      if aws ec2 attach-volume --volume-id "$VOLUME_ID" --instance-id "$iid" --device /dev/sdf >/dev/null 2>&1; then ok=1; break; fi
      sleep 10
    done
    [ $ok = 1 ] || { log "attach: could not attach $VOLUME_ID (other zone, or still held by the last node); continuing without EBS"; return 0; }
    for _ in $(seq 1 60); do [ -e "$dev" ] && break; sleep 2; done
  fi
  [ -e "$dev" ] || { log "attach: device never appeared; continuing without EBS"; return 0; }
  blkid "$dev" >/dev/null 2>&1 || { log "attach: new volume, creating a filesystem"; mkfs.xfs -q "$dev"; }
  mkdir -p $EBS && mount -o noatime "$dev" $EBS
  log "attach: $EBS mounted"
}

verify() {  # verify DIR
  python3 $HERE/verify.py "$1" $HERE/manifest.json 48
}

fetch() {
  mkdir -p $DATA/models
  if [ -f "$EBS_DIR/$MARK" ]; then log "fetch: verified copy on EBS; serving from it"; echo "$EBS_DIR" > $HERE/serve-dir; return; fi
  if [ -f "$LOCAL_DIR/$MARK" ]; then log "fetch: verified copy on local NVMe"; echo "$LOCAL_DIR" > $HERE/serve-dir; return; fi
  s3_tuning
  if aws s3 ls "$S3_PREFIX/$MARK" >/dev/null 2>&1; then
    log "fetch: syncing from S3"
    aws s3 sync "$S3_PREFIX/" "$LOCAL_DIR/" --only-show-errors
  else
    log "fetch: downloading from Hugging Face"
    [ -x $DATA/hfenv/bin/hf ] || { python3 -m venv $DATA/hfenv 2>/dev/null || { apt-get update -q && apt-get install -y -q python3-venv && python3 -m venv $DATA/hfenv; }; $DATA/hfenv/bin/pip install -q -U "huggingface_hub[hf_xet]"; }
    HF_XET_HIGH_PERFORMANCE=1 $DATA/hfenv/bin/hf download $REPO --revision $REV --local-dir "$LOCAL_DIR" --max-workers 16
  fi
  log "fetch: verifying checksums"
  verify "$LOCAL_DIR"
  touch "$LOCAL_DIR/$MARK"
  echo "$LOCAL_DIR" > $HERE/serve-dir
  log "fetch: done"
}

serve() {
  local dir; dir=$(cat $HERE/serve-dir)
  docker rm -f kimi >/dev/null 2>&1 || true
  # --trust-remote-code runs Python from the model directory as root in a
  # privileged container. The .py files are checked against manifest.json by
  # fetch; encoding_k3.py differs from stock Kimi by one reviewed hunk.
  docker run -d --name kimi --restart unless-stopped --gpus all --privileged --ipc=host \
    -p 127.0.0.1:8000:8000 \
    -v "$dir":/model:ro \
    -e VLLM_ENGINE_READY_TIMEOUT_S=3600 -e HF_HUB_OFFLINE=1 \
    $IMAGE /model \
    --served-model-name $NAME \
    --trust-remote-code \
    --override-generation-config '{"temperature":0.95,"top_p":0.95}' \
    --tensor-parallel-size 8 --load-format fastsafetensors --max-num-seqs 128 \
    --no-enable-flashinfer-autotune --enable-auto-tool-choice \
    --tool-call-parser kimi_k3 --reasoning-parser kimi_k3
  log "serve: container started from $dir"
  cat > /etc/systemd/system/kimi-proxy.service <<UNIT
[Unit]
Description=Role-rewriting proxy for Codex (127.0.0.1:8001 -> 127.0.0.1:8000)
After=network.target

[Service]
ExecStart=/usr/bin/python3 $HERE/kimi_proxy.py
Restart=always
User=nobody

[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload && systemctl enable --now kimi-proxy.service >/dev/null 2>&1
  log "serve: proxy listening on 127.0.0.1:8001"
}

persist() {
  [ -f "$LOCAL_DIR/$MARK" ] || { log "persist: no verified local copy to persist"; return 0; }
  if mountpoint -q $EBS && [ ! -f "$EBS_DIR/$MARK" ]; then
    log "persist: copying to EBS"
    mkdir -p "$EBS_DIR"
    (cd "$LOCAL_DIR" && find . -type f -not -path './.cache/*' -not -name "$MARK" -print0 | xargs -0 -P 8 -I{} cp --parents {} "$EBS_DIR/")
    sync -f "$EBS_DIR"   # the copy lands in page cache first; flush before trusting it
    verify "$EBS_DIR" && touch "$EBS_DIR/$MARK" && sync -f "$EBS_DIR" && log "persist: EBS copy verified"
  fi
  s3_tuning
  if ! aws s3 ls "$S3_PREFIX/$MARK" >/dev/null 2>&1; then
    log "persist: copying to S3"
    aws s3 sync "$LOCAL_DIR/" "$S3_PREFIX/" --exclude ".cache/*" --exclude "$MARK" --only-show-errors
    aws s3 cp "$LOCAL_DIR/$MARK" "$S3_PREFIX/$MARK" --only-show-errors && log "persist: S3 copy complete"
  fi
}

case "${1:-all}" in
  assets) assets ;;
  disks) disks ;;
  attach) attach ;;
  fetch) fetch ;;
  serve) serve ;;
  persist) persist ;;
  all) assets; disks; attach; fetch; serve; persist ;;
  *) echo "usage: $0 {assets|disks|attach|fetch|serve|persist|all}"; exit 2 ;;
esac
