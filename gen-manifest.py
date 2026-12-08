import hashlib, json, os
d = "/opt/strata/components/engine/strata-engine"
files = []
for n in sorted(os.listdir(d)):
    p = os.path.join(d, n)
    if os.path.isfile(p) and n != "engine-component.json":
        h = hashlib.sha256()
        with open(p, "rb") as f:
            for c in iter(lambda: f.read(1 << 20), b""):
                h.update(c)
        files.append({"path": n, "sha256": h.hexdigest(), "bytes": os.path.getsize(p)})
m = {"schema_version": 2, "id": "strata-engine", "name": "strata-engine", "version": "0.1.66",
     "platform": "linux-x86_64", "backend": "cuda", "variant": "cuda13",
     "archs": ["sm_75", "sm_80", "sm_86", "sm_89", "sm_120"],
     "min_driver": {"nvidia": "580.0"}, "build_id": "7c16e2d38bef8f3b-cuda13.0",
     "entrypoint": "strata-poly", "files": files, "signature": None}
json.dump(m, open(os.path.join(d, "engine-component.json"), "w"), indent=1)
print("manifest files:", [f["path"] for f in files])
