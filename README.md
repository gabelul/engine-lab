engine-lab: baked serving image for pitwall engine trials (PolyStrata).

`docker build` produces an image with the PolyStrata terminal (built from the
pinned release commit), their release engine binary (sha256-pinned), the three
CUDA runtime libs it needs, and the Qwen3.6-35B-A3B UD-Q3_K_M GGUF
(sha256-pinned against the upstream HF LFS object, Apache-2.0).

Boot: a tiny file server serves /data until handover, then their docker
entrypoint runs with MODEL_PATH=/models. The serving API key arrives as the
ENGINE_LAB_API_KEY env var at runtime — nothing secret is baked in.
