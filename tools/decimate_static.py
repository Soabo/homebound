# Reduziert ein ungeriggtes, texturiertes GLB (ein Netz) auf N Dreiecke.
# Seit 15.12. (Christian: „komische Texturen“ – die alte Fassung nahm die Bildkoordinaten vom nächsten Original-Dreieck,
# das gab Scherbenmuster): MeshLab-Verkleinerung MIT Textur (quadric edge collapse with texture). Die Bildkoordinaten
# hängen an den Dreiecksecken (wedge) und bleiben beim Zusammenlegen erhalten; Nähte zwischen Bildteilen bleiben stehen.
# Aufruf: python3 tools/decimate_static.py QUELLE ZIEL DREIECKE
import sys, struct, numpy as np, trimesh, pymeshlab
from pygltflib import GLTF2, BufferView
src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
loose = len(sys.argv) > 4 and sys.argv[4] == "loose"   # Nähte dürfen mitwandern (Laub: viele Bildteile, sonst kaum kleiner)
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
P = read(p.attributes.POSITION).astype(np.float64); UV = read(p.attributes.TEXCOORD_0).astype(np.float64)
F = read(p.indices).reshape(-1, 3).astype(np.int64)
# Punkte an gleicher Stelle verschweißen, Bildkoordinaten je Ecke mitnehmen
key = np.round(P / max(np.ptp(P, axis=0).max(), 1e-9) * 1e6).astype(np.int64)
_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
inv = inv.reshape(-1)
WV = P[first]
WF = inv[F].astype(np.int32)
WUV = UV[F].reshape(-1, 2)
ok = (WF[:, 0] != WF[:, 1]) & (WF[:, 1] != WF[:, 2]) & (WF[:, 0] != WF[:, 2])
WF = WF[ok]; WUV = WUV.reshape(-1, 3, 2)[ok].reshape(-1, 2)
# über eine OBJ-Datei mit Material, damit MeshLab die Bildkoordinaten einem Bild zuordnet
import tempfile, os
tmp = tempfile.mkdtemp()
from PIL import Image
Image.new("RGB", (4, 4)).save(os.path.join(tmp, "t.png"))
with open(os.path.join(tmp, "m.mtl"), "w") as fo:
    fo.write("newmtl m\nmap_Kd t.png\n")
with open(os.path.join(tmp, "m.obj"), "w") as fo:
    fo.write("mtllib m.mtl\n")
    fo.write("".join("v %.7f %.7f %.7f\n" % tuple(v) for v in WV))
    fo.write("".join("vt %.7f %.7f\n" % tuple(t) for t in WUV))
    fo.write("usemtl m\n")
    fo.write("".join("f %d/%d %d/%d %d/%d\n" % (f[0] + 1, 3 * i + 1, f[1] + 1, 3 * i + 2, f[2] + 1, 3 * i + 3) for i, f in enumerate(WF)))
ms = pymeshlab.MeshSet()
ms.load_new_mesh(os.path.join(tmp, "m.obj"))
if len(WF) > target:
    ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=target, qualitythr=(0.05 if loose else 0.4), extratcoordw=(0.3 if loose else 1.0),
            preserveboundary=not loose, boundaryweight=1.0, optimalplacement=True, preservenormal=True, planarquadric=True)
m = ms.current_mesh()
V = m.vertex_matrix(); FF = m.face_matrix(); W = m.wedge_tex_coord_matrix()
print("reduziert", len(FF))
nP = V[FF].reshape(-1, 3).astype(np.float32)
nUV = W.reshape(-1, 2).astype(np.float32)
r = trimesh.Trimesh(V, FF, process=False)
nN = r.vertex_normals[FF].reshape(-1, 3).astype(np.float32)
# gleiche Ecken (Ort + Bildkoordinate) wieder zusammenfassen
corner = np.concatenate([nP, nUV], axis=1)
ck = np.round(corner * 1e5).astype(np.int64)
_, cfirst, cinv = np.unique(ck, axis=0, return_index=True, return_inverse=True)
nP = nP[cfirst]; nUV = nUV[cfirst]; nN = nN[cfirst]
nF = cinv.reshape(-1).astype(np.uint32)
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
