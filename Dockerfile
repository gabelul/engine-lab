FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 ca-certificates libgomp1 libatomic1 libnuma1 zlib1g curl git && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/*

# PolyStrata terminal archive, built natively on this amd64 runner at the
# pinned release commit.
RUN git clone --depth 1 https://github.com/simplexai-labs/PolyStrata.git /src && \
    cd /src && \
    git fetch --depth 1 origin 461eeedf3863208539302fe731624cfc2dbfd16e && \
    git checkout 461eeedf3863208539302fe731624cfc2dbfd16e && \
    python3 tools/packaging/package_terminal.py --out /tmp/tout --target linux-x86_64 && \
    mkdir -p /opt/strata && \
    tar -xzf /tmp/tout/strata-terminal-0.1.66-linux-x86_64.tar.gz -C /opt/strata && \
    mv /opt/strata/strata-terminal-0.1.66-linux-x86_64 /opt/strata/terminal && \
    /opt/strata/terminal/bin/strata --version && \
    cp /src/tools/docker/entrypoint.sh /opt/strata/entrypoint.sh && \
    sed -i 's/--access lan --port/--access address --listen :: --port/' /opt/strata/entrypoint.sh && \
    grep -q "access address --listen ::" /opt/strata/entrypoint.sh

# Release engine binary (sha256-pinned) + runtime manifest.
RUN mkdir -p /opt/strata/components/engine/strata-engine /tmp/pkg && \
    curl -fsSL -o /tmp/poly.tar.gz \
      https://github.com/simplexai-labs/PolyStrata/releases/download/v0.2.20-poly.12/strata-poly-linux-x64-cuda13-7c16e2d38bef8f3b.tar.gz && \
    echo "ab51d2677c1d518257a7ab624649d1370028f5e951fb27f3da0eebd3a3189e74  /tmp/poly.tar.gz" | sha256sum -c - && \
    tar -xzf /tmp/poly.tar.gz -C /tmp/pkg && \
    cp /tmp/pkg/strata-poly /tmp/pkg/BUILD.json /opt/strata/components/engine/strata-engine/

COPY gen-manifest.py /tmp/gen-manifest.py
RUN python3 /tmp/gen-manifest.py

# Only the three .so files strata-poly actually needs (driver comes from host).
RUN echo "deb [trusted=yes] https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2404/x86_64 /" \
      > /etc/apt/sources.list.d/cuda-nvidia.list && \
    apt-get update -qq && \
    cd /tmp && apt-get download cuda-cudart-13-0 libcublas-13-0 >/dev/null && \
    mkdir -p /tmp/debx && \
    for d in /tmp/*.deb; do dpkg -x "$d" /tmp/debx; done && \
    find /tmp/debx \( -name "libcudart.so.13*" -o -name "libcublas.so.13*" -o -name "libcublasLt.so.13*" \) \
      -exec cp -L {} /opt/strata/components/engine/strata-engine/ \; && \
    rm -rf /tmp/debx /tmp/*.deb && ls /opt/strata/components/engine/strata-engine/

# Model weights, sha256-pinned against the upstream HF LFS object (Apache-2.0).
RUN mkdir -p /models && \
    curl -fsSL -o /models/Qwen3.6-35B-A3B-UD-Q3_K_M.gguf \
      "https://huggingface.co/unsloth/Qwen3.6-35B-A3B-GGUF/resolve/main/Qwen3.6-35B-A3B-UD-Q3_K_M.gguf" && \
    echo "1b715841683f960bd9a49f008181bd910ee169b78d4cf465b6fde7f4d929ff99  /models/Qwen3.6-35B-A3B-UD-Q3_K_M.gguf" | sha256sum -c -

COPY lab/ /lab/
RUN chmod +x /lab/*.sh /opt/strata/entrypoint.sh \
      /opt/strata/components/engine/strata-engine/strata-poly && mkdir -p /data

ENTRYPOINT ["/bin/bash", "/lab/run.sh"]
