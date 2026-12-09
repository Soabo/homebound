# Reduziert ein ungeriggtes, texturiertes GLB (ein Netz) auf N Dreiecke.
# UV: jedes neue Dreieck nimmt sein Bild vom nächsten Original-Dreieck (Punkte je Dreieck getrennt → keine
# verschmierten Nähte). Aufruf: python3 tools/decimate_static.py QUELLE ZIEL DREIECKE
import sys, json, struct, numpy as np, trimesh, fast_simplification
from pygltflib import GLTF2, BufferView
src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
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
orig = trimesh.Trimesh(P, F, process=False)
weld = trimesh.Trimesh(P, F, process=True)
v, f = fast_simplification.simplify(weld.vertices.astype(np.float32), weld.faces, target_reduction=max(0.0, 1 - target / len(weld.faces)))
r = trimesh.Trimesh(v, f, process=False)
print("reduziert", len(r.faces))
# je neues Dreieck: nächstes Original-Dreieck über den Schwerpunkt
from scipy.spatial import cKDTree
# nächstes Original-Dreieck: unter den 6 nächsten Schwerpunkten das mit der ähnlichsten Ausrichtung
_, cand = cKDTree(orig.triangles_center).query(r.triangles_center, k=6)
align = (orig.face_normals[cand] * r.face_normals[:, None, :]).sum(2)
tri = cand[np.arange(len(cand)), np.argmax(align, axis=1)]
corners = r.vertices[r.faces].reshape(-1, 3)
otri = np.repeat(tri, 3)
bary = trimesh.triangles.points_to_barycentric(orig.triangles[otri], corners)
bary = np.clip(bary, -0.2, 1.2)
nUV = (UV[F[otri]] * bary[:, :, None]).sum(1).astype(np.float32)
nP = corners.astype(np.float32)
nN = np.repeat(r.face_normals, 3, axis=0).astype(np.float32)
# weiche Normalen: Punktnormale des verschweißten Netzes
vn = r.vertex_normals[r.faces].reshape(-1, 3).astype(np.float32)
nN = vn
nF = np.arange(len(nP), dtype=np.uint32)
replace = {p.attributes.POSITION: nP, p.attributes.NORMAL: nN, p.attributes.TEXCOORD_0: nUV, p.indices: nF}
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
