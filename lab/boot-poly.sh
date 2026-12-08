#!/bin/bash
# v4: everything pre-baked except nothing — terminal, engine, cuda libs and
# the model GGUF are in the image; boot is sidecar -> facts -> handover in
# under a minute. The API key comes from the container env (Worker secret),
# never from a file in the image.
set -u
: "${ENGINE_LAB_API_KEY:?ENGINE_LAB_API_KEY env missing — refusing to serve unauthenticated}"
mkdir -p /data
python3 /lab/status.py >>/data/sidecar.log 2>&1 &
sleep 1
{
echo "=== step0 container up $(date -u '+%H:%M:%S') image-v4"
echo "== step1 facts"
{ nvidia-smi; echo ---RAM-MB---; free -m; echo ---DISK-MB---; df -m /; echo ---GLIBC---; ldd --version | head -1; echo ---CPUS---; nproc; } > /data/facts-host.txt 2>&1 || true
head -12 /data/facts-host.txt
echo "== step2 strata CLI check"
/opt/strata/terminal/bin/strata --version || { echo "FAILED strata CLI"; tail -f /dev/null; }
echo "== step3 handover: kill sidecar, exec entrypoint"
pkill -f status.py 2>/dev/null || true
sleep 1
export LD_LIBRARY_PATH=/opt/strata/components/engine/strata-engine
export STRATA_COMPONENTS_DIR=/opt/strata/components
export STRATA_INSTALL_DIR=/data/install
export XDG_STATE_HOME=/data/state
export XDG_CONFIG_HOME=/data/config
export HOME=/data/home
export STRATA_IN_DOCKER=1
export PYTHONUNBUFFERED=1
export PORT=8080
export MODEL_PATH=/models
export API_KEY="$ENGINE_LAB_API_KEY"
exec /opt/strata/entrypoint.sh run
} >> /data/lab.log 2>&1
echo "=== script exited unexpectedly — container staying alive for post-mortem" >> /data/lab.log
tail -f /dev/null
