# Reduziert ein geriggtes GLB (ein Netz, eine Haut) auf N Dreiecke und überträgt Knochen-Gewichte vom nächsten Originalpunkt.
import sys, numpy as np, trimesh, fast_simplification
from scipy.spatial import cKDTree
from pygltflib import GLTF2, BufferView, Accessor
src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
g = GLTF2().load(src)
blob = g.binary_blob()
def read(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a.type]
    off = (bv.byteOffset or 0) + (a.byteOffset or 0)
    st = bv.byteStride or np.dtype(dt).itemsize * n
    raw = np.frombuffer(blob, np.uint8, count=st * (a.count - 1) + np.dtype(dt).itemsize * n, offset=off)
    out = np.lib.stride_tricks.as_strided(raw, shape=(a.count, np.dtype(dt).itemsize * n), strides=(st, 1)).copy()
    return out.view(dt).reshape(a.count, n)
p = g.meshes[0].primitives[0]
P = read(p.attributes.POSITION); J = read(p.attributes.JOINTS_0); W = read(p.attributes.WEIGHTS_0)
F = read(p.indices).reshape(-1, 3).astype(np.int64)
m = trimesh.Trimesh(P, F, process=True)          # verschweißt doppelte Punkte
print("verschweißt", len(m.vertices), len(m.faces))
v, f = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces, target_reduction=max(0.0, 1 - target / len(m.faces)))
r = trimesh.Trimesh(v, f, process=True)
print("reduziert", len(r.vertices), len(r.faces))
_, idx = cKDTree(P).query(r.vertices)
nJ = J[idx]; nW = W[idx].astype(np.float32); nW /= nW.sum(1, keepdims=True)
nP = r.vertices.astype(np.float32); nN = r.vertex_normals.astype(np.float32); nF = r.faces.astype(np.uint32).ravel()
replace = {p.attributes.POSITION: nP, p.attributes.NORMAL: nN, p.attributes.JOINTS_0: nJ.astype(np.uint8), p.attributes.WEIGHTS_0: nW, p.indices: nF}
# neuen Puffer bauen: alte Ansichten übernehmen, Netz-Ansichten ersetzen
mesh_views = {g.accessors[i].bufferView for i in replace}
new = bytearray(); view_map = {}
for vi, bv in enumerate(g.bufferViews):
    if vi in mesh_views:
        continue
    while len(new) % 4: new.append(0)
    view_map[vi] = len(new)
    new += blob[(bv.byteOffset or 0):(bv.byteOffset or 0) + bv.byteLength]
for vi, off in view_map.items():
    g.bufferViews[vi].byteOffset = off
for ai, arr in replace.items():
    while len(new) % 4: new.append(0)
    a = g.accessors[ai]
    data = arr.tobytes()
    g.bufferViews.append(BufferView(buffer=0, byteOffset=len(new), byteLength=len(data), target=34963 if ai == p.indices else 34962))
    new += data
    a.bufferView = len(g.bufferViews) - 1; a.byteOffset = 0; a.count = len(arr) if arr.ndim > 1 else arr.size
    if ai == p.attributes.POSITION:
        a.min = nP.min(0).tolist(); a.max = nP.max(0).tolist()
    elif a.min is not None:
        a.min = None; a.max = None
    if ai == p.indices:
        a.componentType = 5125
for bv in g.bufferViews:
    if bv.byteStride: bv.byteStride = None
g.buffers[0].byteLength = len(new)
# GLB selbst schreiben (pygltflib.save packte die Puffer um)
import json, struct
g.buffers[0].uri = None
js = g.to_json().encode("utf-8")
js += b" " * ((4 - len(js) % 4) % 4)
bin_ = bytes(new) + b"\0" * ((4 - len(new) % 4) % 4)
with open(dst, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(bin_), 0x004E4942)); f.write(bin_)
print("gespeichert", dst)
