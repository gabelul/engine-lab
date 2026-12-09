#!/bin/bash
# v5 thin image: pull fast, download the GGUF at runtime with resume, full
# progress visible over the :8080 sidecar the whole time.
set -u
: "${ENGINE_LAB_API_KEY:?ENGINE_LAB_API_KEY env missing — refusing to serve unauthenticated}"
mkdir -p /data/gguf /data/logs
python3 /lab/status.py >>/data/sidecar.log 2>&1 &
GGUF=/data/gguf/Qwen3.6-35B-A3B-UD-Q3_K_M.gguf
SHA=1b715841683f960bd9a49f008181bd910ee169b78d4cf465b6fde7f4d929ff99
{
echo "=== step0 container up $(date -u '+%H:%M:%S') image-v5-thin"
echo "== step1 facts"
{ nvidia-smi; echo ---RAM-MB---; free -m; echo ---DISK-MB---; df -m / /data; echo ---CPUS---; nproc; } > /data/facts-host.txt 2>&1 || true
head -14 /data/facts-host.txt
echo "== step2 model download (resume, mirror-first)"
if [ -s "$GGUF" ] && echo "$SHA  $GGUF" | sha256sum -c - >/dev/null 2>&1; then
  echo "model already present + verified, skipping download"
else
  for EP in https://hf-mirror.com https://huggingface.co; do
    echo "-- trying $EP at $(date -u '+%H:%M:%S')"
    curl -fL -C - --retry 8 --retry-delay 5 --retry-all-errors --connect-timeout 20 \
      -o "$GGUF.part" "$EP/unsloth/Qwen3.6-35B-A3B-GGUF/resolve/main/Qwen3.6-35B-A3B-UD-Q3_K_M.gguf" \
      2>&1 | tail -2
    if [ -s "$GGUF.part" ]; then mv "$GGUF.part" "$GGUF"; break; fi
  done
fi
echo "== step3 verify sha256"
echo "$SHA  $GGUF" | sha256sum -c - || { echo "FAILED sha256"; tail -f /dev/null; }
ls -la /data/gguf/
echo "== step4 handover: kill sidecar, exec entrypoint"
pkill -f status.py 2>/dev/null || true
sleep 1
export LD_LIBRARY_PATH=/opt/strata/components/engine/strata-engine
export STRATA_COMPONENTS_DIR=/opt/strata/components
export STRATA_INSTALL_DIR=/data/install
export XDG_STATE_HOME=/data/state XDG_CONFIG_HOME=/data/config HOME=/data/home
export STRATA_IN_DOCKER=1 PYTHONUNBUFFERED=1
export PORT=8080 MODEL_PATH=/data/gguf API_KEY="$ENGINE_LAB_API_KEY"
exec /opt/strata/entrypoint.sh run
} >> /data/lab.log 2>&1
echo "=== script exited unexpectedly — container staying alive for post-mortem" >> /data/lab.log
tail -f /dev/null
