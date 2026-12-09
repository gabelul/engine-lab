#!/bin/bash
# v7 boot: single-stream resume download straight to the final file.
# Salad home nodes cap per-instance DISK WRITES (~17GB observed): chunked
# download + assembly doubles the bytes and dies at ~99%. One sequential
# write pass fits the budget; mirror first, upstream fallback.
set -u
: "${ENGINE_LAB_API_KEY:?ENGINE_LAB_API_KEY env missing — refusing to serve unauthenticated}"
mkdir -p /data/gguf
python3 /lab/status.py >>/data/sidecar.log 2>&1 &
GGUF=/data/gguf/Qwen3.6-35B-A3B-UD-IQ1_M.gguf
SHA=0dc2488c89d916c5599f7c03a286cd8f37a6a75a02bc13caf41c6bac26d70c9e
{
echo "=== v7 boot $(date -u '+%H:%M:%S')"
nvidia-smi 2>&1 | head -12
echo "---DISK---"; df -m /data | tail -1
echo "== step2 model download (single stream, resume)"
( while :; do
    SZ=0; [ -f "$GGUF" ] && SZ=$(stat -c%s "$GGUF")
    echo "-- have $((SZ/1048576))MiB $(date -u '+%H:%M:%S')"
    sleep 60
  done ) &
MON=$!
for EP in https://hf-mirror.com https://huggingface.co; do
  echo "-- trying $EP $(date -u '+%H:%M:%S')"
  curl -fL -C - --retry 10 --retry-delay 4 --retry-all-errors --connect-timeout 20 \
    --speed-limit 10240 --speed-time 90 \
    -o "$GGUF" "$EP/unsloth/Qwen3.6-35B-A3B-GGUF/resolve/main/Qwen3.6-35B-A3B-UD-IQ1_M.gguf" \
    2>&1 | tail -1
  echo "$SHA  $GGUF" | sha256sum -c - >/dev/null 2>&1 && break
done
kill $MON 2>/dev/null
echo "== step3 verify"
echo "$SHA  $GGUF" | sha256sum -c - || { echo "FAILED sha256"; tail -f /dev/null; }
ls -la /data/gguf/
echo "-- verify ok $(date -u '+%H:%M:%S'), handover"
pkill -f status.py 2>/dev/null || true
sleep 1
export LD_LIBRARY_PATH=/opt/strata/components/engine/strata-engine
export STRATA_COMPONENTS_DIR=/opt/strata/components
export STRATA_INSTALL_DIR=/data/install
export XDG_STATE_HOME=/data/state XDG_CONFIG_HOME=/data/config HOME=/data/home
export STRATA_IN_DOCKER=1 PYTHONUNBUFFERED=1
export PORT=8080 MODEL_PATH=/data/gguf API_KEY="$ENGINE_LAB_API_KEY"
exec /opt/strata/entrypoint.sh run
echo "=== v7 exited unexpectedly rc=$?"
tail -f /dev/null
} >> /data/lab.log 2>&1
