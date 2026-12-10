# Rechnet einem unbewegten Vierbeiner-Modell (ein Netz, Front +z) ein einfaches Skelett ein:
# Root (Rumpf), Head (Hals + Kopf), Tail, Leg0..3 (Hüfte/Schulter) mit Knee0..3 (Knie/Sprunggelenk).
# Gewichte nach Lage der Punkte (Werte in data/world/animal_models.json, "rig"), mit weichen Übergängen.
# Aufruf: python3 tools/rig_quadruped.py QUELLE ZIEL TIER   (TIER = Schlüssel in animal_models.json)
import sys, json, struct
import numpy as np
from pygltflib import GLTF2, BufferView, Accessor, Node, Skin

src, dst, kind = sys.argv[1], sys.argv[2], sys.argv[3]
cfg = json.load(open("data/world/animal_models.json"))[kind]["rig"]
g = GLTF2().load(src)
blob = g.binary_blob()


def read(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a.type]
    off = (bv.byteOffset or 0) + (a.byteOffset or 0)
    return np.frombuffer(blob, dt, a.count * n, off).reshape(a.count, n)


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


prim = g.meshes[0].primitives[0]
P = read(prim.attributes.POSITION).astype(np.float64)
x, y, z = P[:, 0], P[:, 1], P[:, 2]
b = cfg.get("blend", 0.06)
foot = y.min()

# Knochen: Name, Elternteil, Lage (Datei-Einheiten)
bones = [("Root", -1, [0.0, cfg["hip"], (cfg["front_z"] + cfg["hind_z"]) * 0.5])]
legs = []
for k, (side, zc) in enumerate([(-1, cfg["front_z"]), (1, cfg["front_z"]), (-1, cfg["hind_z"]), (1, cfg["hind_z"])]):
    legs.append((side, zc))
for k, (side, zc) in enumerate(legs):
    xs = np.median(x[(y < cfg["belly"]) & (np.abs(z - zc) < cfg["zone"]) & (np.sign(x) == side)]) if True else 0.0
    bones.append(("Leg%d" % k, 0, [float(xs), cfg["hip"], zc]))
for k, (side, zc) in enumerate(legs):
    m = (np.abs(y - cfg["knee"]) < 0.05) & (np.abs(z - zc) < cfg["zone"]) & (np.sign(x) == side)
    kz = float(np.median(z[m])) if m.any() else zc
    kx = float(np.median(x[m])) if m.any() else bones[1 + k][2][0]
    bones.append(("Knee%d" % k, 1 + k, [kx, cfg["knee"], kz]))
bones.append(("Head", 0, [0.0, cfg["neck"][0], cfg["neck"][1]]))
has_tail = "tail" in cfg
if has_tail:
    bones.append(("Tail", 0, [0.0, cfg["tail"][0], cfg["tail"][1]]))
idx = {n: i for i, (n, _, _) in enumerate(bones)}

nv = len(P)
W = np.zeros((nv, len(bones)))
# Schwanz zuerst (darf nicht zu einem Bein gehören)
w_tail = ss(cfg["tail_z"] + b, cfg["tail_z"] - b, z) if has_tail else np.zeros(nv)
# Beine: unterhalb des Bauchs, im Bereich des Beins
w_leg_all = ss(cfg["belly"] + b, cfg["belly"] - b, y) * (1 - w_tail)
for k, (side, zc) in enumerate(legs):
    zone = ss(cfg["zone"] + b, cfg["zone"] - b, np.abs(z - zc))
    sidew = ss(-0.02, 0.02, x * side)
    wl = w_leg_all * zone * sidew
    wk = ss(cfg["knee"] + b, cfg["knee"] - b, y)
    W[:, idx["Leg%d" % k]] = wl * (1 - wk)
    W[:, idx["Knee%d" % k]] = wl * wk
legsum = W.sum(1)
w_head = ss(cfg["head_z"] - b, cfg["head_z"] + b, z) * ss(cfg["head_y"] - b, cfg["head_y"] + b, y) * (1 - legsum)
W[:, idx["Head"]] = w_head
if has_tail:
    W[:, idx["Tail"]] = w_tail * (1 - legsum)
W[:, idx["Root"]] = np.clip(1 - W.sum(1), 0, 1)
# höchstens 4 Einflüsse
order = np.argsort(-W, axis=1)[:, :4]
J4 = order.astype(np.uint16)
W4 = np.take_along_axis(W, order, 1).astype(np.float32)
W4 /= W4.sum(1, keepdims=True)
for n, _, _ in bones:
    print("%-6s %6d Punkte" % (n, int((W[:, idx[n]] > 0.5).sum())))

# --- Datei schreiben: Knochen-Knoten, Haut, Gewichte ---
new = bytearray(blob)
def push(arr, target=None):
    while len(new) % 4:
        new.append(0)
    off = len(new)
    data = arr.tobytes()
    new.extend(data)
    g.bufferViews.append(BufferView(buffer=0, byteOffset=off, byteLength=len(data), target=target))
    return len(g.bufferViews) - 1

g.accessors.append(Accessor(bufferView=push(J4, 34962), componentType=5123, count=nv, type="VEC4"))
prim.attributes.JOINTS_0 = len(g.accessors) - 1
g.accessors.append(Accessor(bufferView=push(W4, 34962), componentType=5126, count=nv, type="VEC4"))
prim.attributes.WEIGHTS_0 = len(g.accessors) - 1
ibm = []
for n, parent, pos in bones:
    m = np.eye(4, dtype=np.float32); m[:3, 3] = -np.array(pos, np.float32)
    ibm.append(m.T.ravel())   # glTF: spaltenweise
g.accessors.append(Accessor(bufferView=push(np.array(ibm, np.float32)), componentType=5126, count=len(bones), type="MAT4"))
ibm_acc = len(g.accessors) - 1
first = len(g.nodes)
for i, (n, parent, pos) in enumerate(bones):
    local = np.array(pos) - (np.array(bones[parent][2]) if parent >= 0 else 0)
    g.nodes.append(Node(name=n, translation=[float(v) for v in local], children=[]))
for i, (n, parent, pos) in enumerate(bones):
    if parent >= 0:
        g.nodes[first + parent].children.append(first + i)
mesh_node = next(i for i, nd in enumerate(g.nodes) if nd.mesh == 0)
g.skins.append(Skin(name=kind, joints=[first + i for i in range(len(bones))], skeleton=first, inverseBindMatrices=ibm_acc))
g.nodes[mesh_node].skin = 0
g.scenes[0].nodes.append(first)
g.buffers[0].byteLength = len(new)
g.buffers[0].uri = None
js = g.to_json().encode("utf-8")
js += b" " * ((4 - len(js) % 4) % 4)
bin_ = bytes(new) + b"\0" * ((4 - len(new) % 4) % 4)
with open(dst, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(bin_), 0x004E4942)); f.write(bin_)
print("gespeichert", dst)
