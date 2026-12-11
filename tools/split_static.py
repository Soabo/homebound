# Schneidet aus einem ungeriggten, texturierten GLB (ein Netz) einen Teil heraus.
# Aufruf: python3 tools/split_static.py QUELLE ZIEL BEDINGUNG
#   BEDINGUNG: "x<0.3" / "z>-0.1" (Schwerpunkt der Dreiecke) oder "comp:N" (N-größtes zusammenhängendes Teil, 0 = größtes)
#   oder "list" (zeigt die Teile mit Größe und Lage).
import sys, json, struct, numpy as np, trimesh
from pygltflib import GLTF2, BufferView
src, dst, cond = sys.argv[1], sys.argv[2], sys.argv[3]
g = GLTF2().load(src)
blob = g.binary_blob()
def read(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a.type]
    off = (bv.byteOffset or 0) + (a.byteOffset or 0)
    st = bv.byteStride or np.dtype(dt).itemsize * n
    raw = np.frombuffer(blob, np.uint8, count=st * (a.count - 1) + np.dtype(dt).itemsize * n, offset=off)
    out = np.lib.stride_tricks.as_strided(raw, shape=(a.count, np.dtype(dt).itemsize * n), strides=(st, 1)).copy()
    return out.view(dt).reshape(a.count, n)
p = g.meshes[0].primitives[0]
P = read(p.attributes.POSITION); UV = read(p.attributes.TEXCOORD_0)
F = read(p.indices).reshape(-1, 3).astype(np.int64)
C = P[F].mean(1)
if cond.startswith("comp") or cond == "list":
    weld = trimesh.Trimesh(P, F, process=True)
    # Zuordnung Original-Dreieck -> verschweißtes Dreieck (gleiche Reihenfolge, process entfernt keine Flächen außer entarteten)
    labels = trimesh.graph.connected_component_labels(weld.face_adjacency, node_count=len(weld.faces))
    if len(labels) != len(F):
        sys.exit("Teile: Flächenzahl verändert – bitte x</z>-Bedingung nehmen")
    ids, counts = np.unique(labels, return_counts=True)
    order = ids[np.argsort(-counts)]
    if cond == "list":
        for k, i in enumerate(order[:20]):
            m = labels == i
            cc = C[m]
            print(k, "Dreiecke", m.sum(), "Mitte", cc.mean(0).round(3), "min", cc.min(0).round(3), "max", cc.max(0).round(3))
        sys.exit(0)
    keep = labels == order[int(cond.split(":")[1])]
else:
    ax = "xyz".index(cond[0]); val = float(cond[2:])
    keep = C[:, ax] < val if cond[1] == "<" else C[:, ax] > val
Fk = F[keep]
used, inv = np.unique(Fk.reshape(-1), return_inverse=True)
nP = P[used].astype(np.float32); nUV = UV[used].astype(np.float32)
nN = read(p.attributes.NORMAL)[used].astype(np.float32) if p.attributes.NORMAL is not None else None
nF = inv.astype(np.uint32)
print("Dreiecke", len(Fk))
replace = {p.attributes.POSITION: nP, p.attributes.TEXCOORD_0: nUV, p.indices: nF}
if nN is not None:
    replace[p.attributes.NORMAL] = nN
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
# übrige Eckpunkt-Daten (z. B. Farben) gibt es danach nicht mehr
for k in list(vars(p.attributes).keys()):
    if getattr(p.attributes, k) is not None and k not in ("POSITION", "NORMAL", "TEXCOORD_0"):
        setattr(p.attributes, k, None)
for bv in g.bufferViews:
    if bv.byteStride: bv.byteStride = None
g.buffers[0].byteLength = len(new)
g.buffers[0].uri = None
js = g.to_json().encode("utf-8")
js += b" " * ((4 - len(js) % 4) % 4)
bin_ = bytes(new) + b"\0" * ((4 - len(new) % 4) % 4)
with open(dst, "wb") as fo:
    fo.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
    fo.write(struct.pack("<II", len(js), 0x4E4F534A)); fo.write(js)
    fo.write(struct.pack("<II", len(bin_), 0x004E4942)); fo.write(bin_)
print("gespeichert", dst)
