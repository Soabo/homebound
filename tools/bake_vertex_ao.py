"""Rechnet in ein (geriggtes) GLB je Punkt ein, wie tief er in einer Mulde liegt (Augenhöhlen, Mund, Rippen) → Punktfarbe COLOR_0.
Für Körper ohne Farbbild, z. B. den Gläsernen. Aufruf: python3 tools/bake_vertex_ao.py EIN.glb AUS.glb [Reichweite]"""
import json, struct, sys
import numpy as np, trimesh

src, dst = sys.argv[1], sys.argv[2]
reach = float(sys.argv[3]) if len(sys.argv) > 3 else 0.12
b = open(src, "rb").read()
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n])
blob = bytearray(b[28 + n:])
p = j["meshes"][0]["primitives"][0]


def read(i, dt, k):
    a = j["accessors"][i]
    o = j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(bytes(blob), dt, a["count"] * k, o).reshape(-1, k)


P = read(p["attributes"]["POSITION"], np.float32, 3).astype(np.float64)
N = read(p["attributes"]["NORMAL"], np.float32, 3).astype(np.float64)
ct = {5125: np.uint32, 5123: np.uint16}[j["accessors"][p["indices"]]["componentType"]]
F = read(p["indices"], ct, 1).reshape(-1, 3).astype(np.int64)
m = trimesh.Trimesh(P, F, process=False)
rng = np.random.default_rng(1)
K = 96
hit = np.zeros(len(P))
for k in range(K):
    d = rng.normal(size=P.shape)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    d = N + d
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
    o = P + N * 0.0015
    loc, ray, _ = m.ray.intersects_location(o, d, multiple_hits=False)
    dist = np.linalg.norm(loc - o[ray], axis=1)
    hit[ray] += np.clip(1.0 - dist / reach, 0, 1)
ao = np.clip(1.0 - hit / K * 1.25, 0, 1)
print("Mulden: min %.2f, Mittel %.2f" % (ao.min(), ao.mean()))
c = np.repeat((ao * 255).round().astype(np.uint8)[:, None], 4, 1)
c[:, 3] = 255
blob += b"\0" * (-len(blob) % 4)
off = len(blob)
blob += c.tobytes()
j["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": c.nbytes, "target": 34962})
j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5121, "normalized": True, "count": len(P), "type": "VEC4"})
p["attributes"]["COLOR_0"] = len(j["accessors"]) - 1
j["buffers"][0]["byteLength"] = len(blob)
t = json.dumps(j, separators=(",", ":")).encode()
t += b" " * (-len(t) % 4)
open(dst, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(blob)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
print(dst, len(blob) // 1024, "KB")
