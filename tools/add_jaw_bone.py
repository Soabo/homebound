# Rüstet einem geriggten GLB (Mixamo, ein Netz) einen Unterkiefer-Knochen „mixamorigJaw“ nach (Christian 08.12.: Zerfleischer
# soll das Maul aufreißen). Punkte unter der Maullinie vor dem Gelenk wandern weich vom Kopf auf den Kiefer.
# Aufruf: python3 tools/add_jaw_bone.py QUELLE.glb ZIEL.glb   (Werte unten passen zum Zerfleischer, Datei-Maßstab, Blick nach +z)
import sys, struct, numpy as np
from pygltflib import GLTF2, BufferView, Accessor, Node
# Das Modell hat das Maul schon halb offen: Schnauze vorn bis y 0,46, darunter Zähne/Rachen, Kinn bei y 0,43.
HINGE = np.array([0.0, 0.462, 0.400])      # Kiefergelenk (Mitte)
LIP_Y = (0.452, 0.440)                     # oberhalb bleibt am Kopf, darunter ganz am Kiefer
BACK_Z = (0.395, 0.425)                    # hinter dem Gelenk bleibt es am Kopf (Rachen/Hals dehnt sich)
LOW_Y = 0.395                              # tiefer = Hals, bleibt am Kopf
SIDE_X = 0.05                              # seitlich weiter weg = Wangen, bleibt am Kopf
TUSK_X = 0.022                             # dünne Teile weiter außen = Hauer an den Wangen, bleiben am Kopf
src, dst = sys.argv[1], sys.argv[2]
g = GLTF2().load(src); blob = bytearray(g.binary_blob())
def read(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a.type]
    return np.frombuffer(bytes(blob), dt, count=a.count * n, offset=(bv.byteOffset or 0) + (a.byteOffset or 0)).reshape(a.count, n).copy()
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def trs(n):
    m = np.eye(4)
    if n.matrix: return np.array(n.matrix).reshape(4, 4).T
    if n.scale: m = np.diag(list(n.scale) + [1.0]) @ m
    if n.rotation:
        x, y, z, w = n.rotation
        r = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
        m[:3, :3] = r @ m[:3, :3]
    if n.translation: m[:3, 3] = n.translation
    return m
parent = {}
for i, n in enumerate(g.nodes):
    for c in (n.children or []): parent[c] = i
def glob(i):
    m = trs(g.nodes[i])
    while i in parent:
        i = parent[i]; m = trs(g.nodes[i]) @ m
    return m
skin = g.skins[0]
names = [g.nodes[j].name for j in skin.joints]
if "mixamorigJaw" in names:
    sys.exit("Kiefer ist schon da")
head_node = skin.joints[names.index("mixamorigHead")]
hg = glob(head_node)
# Netz-Knoten-Transformation (Punkte → Raum der Knochen)
mesh_node = [i for i, n in enumerate(g.nodes) if n.mesh is not None][0]
mg = glob(mesh_node)
local = np.linalg.inv(hg) @ np.append(mg[:3, :3] @ HINGE + mg[:3, 3], 1.0)
jaw = Node(name="mixamorigJaw", translation=local[:3].tolist())
g.nodes.append(jaw); ji = len(g.nodes) - 1
g.nodes[head_node].children = (g.nodes[head_node].children or []) + [ji]
jg = hg.copy(); jg[:3, 3] = (hg @ local)[:3]
# Bindematrix anhängen
ibm = read(skin.inverseBindMatrices)
ibm = np.vstack([ibm, np.linalg.inv(jg).T.reshape(1, 16)]).astype(np.float32)
skin.joints.append(ji); jidx = len(skin.joints) - 1
def append(arr, ctype, typ, target=None):
    while len(blob) % 4: blob.append(0)
    data = arr.tobytes()
    g.bufferViews.append(BufferView(buffer=0, byteOffset=len(blob), byteLength=len(data), target=target)); blob.extend(data)
    g.accessors.append(Accessor(bufferView=len(g.bufferViews) - 1, byteOffset=0, componentType=ctype, count=len(arr), type=typ))
    return len(g.accessors) - 1
skin.inverseBindMatrices = append(ibm, 5126, "MAT4")
# Gewichte umverteilen
p = g.meshes[0].primitives[0]
P = read(p.attributes.POSITION); J = read(p.attributes.JOINTS_0).astype(np.int32); W = read(p.attributes.WEIGHTS_0).astype(np.float32)
hidx = [names.index("mixamorigHead"), names.index("mixamorigHeadTop_End")]
head_w = np.zeros(len(P), np.float32)
for h in hidx: head_w += (W * (J == h)).sum(1)
# Dicke je Punkt (dünn = Hauer/Zähne)
import trimesh
F = read(p.indices).reshape(-1, 3).astype(np.int64)
N = read(p.attributes.NORMAL).astype(np.float64); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
tm = trimesh.Trimesh(P.astype(np.float64), F, process=False)
loc, ri, _ = tm.ray.intersects_location(P - N * 1e-4, -N, multiple_hits=False)
T = np.full(len(P), 0.05); T[ri] = np.linalg.norm(loc - P[ri], axis=1)
tusk = ss(0.03, 0.015, T) * ss(TUSK_X, TUSK_X + 0.008, np.abs(P[:, 0]))
jw = (1 - tusk) * ss(*LIP_Y, P[:, 1]) * ss(*BACK_Z, P[:, 2]) * ss(LOW_Y, LOW_Y + 0.02, P[:, 1]) * ss(SIDE_X, SIDE_X - 0.012, np.abs(P[:, 0]))
moved = 0
for v in np.nonzero(jw * head_w > 0.01)[0]:
    take = head_w[v] * jw[v]
    for s in range(4):   # Kopf-Anteile verringern
        if J[v, s] in hidx: W[v, s] *= (1 - jw[v])
    s = int(np.argmin(W[v]))   # schwächsten Platz für den Kiefer nehmen
    W[v, s] = take; J[v, s] = jidx
    W[v] /= W[v].sum(); moved += 1
p.attributes.JOINTS_0 = append(J.astype(np.uint8), 5121, "VEC4", 34962)
p.attributes.WEIGHTS_0 = append(W.astype(np.float32), 5126, "VEC4", 34962)
print("Kiefer an", np.round(HINGE, 3), "– Punkte umgehängt:", moved, "davon ganz:", int((jw > 0.99).sum()))
g.buffers[0].byteLength = len(blob); g.buffers[0].uri = None
js = g.to_json().encode(); js += b" " * ((4 - len(js) % 4) % 4)
bb = bytes(blob) + b"\0" * ((4 - len(blob) % 4) % 4)
with open(dst, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bb)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(bb), 0x004E4942)); f.write(bb)
print("gespeichert", dst)
