#!/bin/bash
# v6: thin image + 16-way chunked GGUF download with per-chunk resume.
# Salad nodes die on a ~39min cadence, so the download must be fast and
# its progress must be visible in /data/lab.log the whole time.
set -u
: "${ENGINE_LAB_API_KEY:?ENGINE_LAB_API_KEY env missing — refusing to serve unauthenticated}"
mkdir -p /data/gguf /data/logs
python3 /lab/status.py >>/data/sidecar.log 2>&1 &
{
echo "=== v6 boot $(date -u '+%H:%M:%S')"
nvidia-smi 2>&1 | head -12
echo "---RAM---"; free -m | head -2
echo "---DISK---"; df -m / /data /tmp; echo ---FS-STAT---; stat -f /data; echo ---WRITE-TEST---; dd if=/dev/zero of=/data/wtest bs=1M count=200 2>&1 | tail -1; rm -f /data/wtest| head -4
URL=https://hf-mirror.com/unsloth/Qwen3.6-35B-A3B-GGUF/resolve/main/Qwen3.6-35B-A3B-UD-Q2_K_XL.gguf
SIZE=12290628576
N=16
CH=$(( (SIZE+N-1)/N ))
cd /data/gguf
pids=""
i=0
while [ $i -lt $N ]; do
  S=$((i*CH)); E=$((S+CH-1)); [ $E -ge $SIZE ] && E=$((SIZE-1))
  (
    while :; do
      SZ=0; [ -f p$i ] && SZ=$(stat -c%s p$i)
      T=$((E-S+1)); [ $SZ -ge $T ] && break
      curl -sfL -r $((S+SZ))-$E -o - --connect-timeout 20 --speed-limit 10240 --speed-time 60 "$URL" >> p$i || sleep 3
    done
  ) &
  pids="$pids $!"
  i=$((i+1))
done
( while :; do T=0; for f in p*; do [ -f "$f" ] && T=$((T+$(stat -c%s $f))); done; echo "-- progress $((T/1048576))MiB/$((SIZE/1048576))MiB $(date -u '+%H:%M:%S')"; sleep 30; done ) &
MON=$!
wait $pids
kill $MON 2>/dev/null
echo "-- chunks complete $(date -u '+%H:%M:%S'), assembling"
cat p0 p1 p2 p3 p4 p5 p6 p7 p8 p9 p10 p11 p12 p13 p14 p15 > Qwen3.6-35B-A3B-UD-Q2_K_XL.gguf
echo "96b9c0af5c77a4ecaabe3983175112b5ece763261c1ece12b2494b692a70dad7  Qwen3.6-35B-A3B-UD-Q2_K_XL.gguf" | sha256sum -c - || { echo "FAILED sha256"; tail -f /dev/null; }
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
echo "=== v6 exited unexpectedly rc=$?"
tail -f /dev/null
} >> /data/lab.log 2>&1
