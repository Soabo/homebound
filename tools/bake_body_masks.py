# Backt Körperstellen eines geriggten Wesens (ein Netz) als Eckpunktfarbe COLOR_0 ins GLB.
# Aufruf: python3 tools/bake_body_masks.py QUELLE.glb ZIEL.glb [mauler|creature]   (Quelle ohne COLOR_0)
#   mauler:   r = Verdeckung/Vertiefung (1 = frei), g = Dünne (Hörner, Stacheln, Krallen, Zähne; 1 = Spitze),
#             b = Bauch/Unterseite, a = Maulinneres (Grenzen MOUTH_*, Datei-Maßstab, Blick nach +z).
#   creature: r = Verdeckung, g = Finger-/Zehenspitzen, b = Brust/Bauch, a = Schädelkuppel (blasser, Adern).
#   seeker:   r = Verdeckung, g = Finger-/Zehenspitzen, b = Brust/Bauch, a = Augenspalt (vorn im Gesicht, vertieft).
import sys, struct, numpy as np, trimesh
from scipy.spatial import cKDTree
from pygltflib import GLTF2, BufferView, Accessor
MOUTH_Z = (0.40, 0.46); MOUTH_Y = (0.53, 0.49)
# Augenspalt des Suchers (relativ zum Kopfknochen, Datei-Maßstab): Normale nach vorn (z), halbe Breite, Höhe (unten an, unten voll, oben voll, oben aus)
SLIT_N, SLIT_W = (0.35, 0.75), 0.014; SLIT_Y = (0.0, 0.03, 0.17, 0.21)
src, dst = sys.argv[1], sys.argv[2]
profile = sys.argv[3] if len(sys.argv) > 3 else "mauler"
g = GLTF2().load(src); blob = bytearray(g.binary_blob())
def read(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a.type]
    return np.frombuffer(bytes(blob), dt, count=a.count * n, offset=(bv.byteOffset or 0) + (a.byteOffset or 0)).reshape(a.count, n).copy()
p = g.meshes[0].primitives[0]
P = read(p.attributes.POSITION).astype(np.float64); N = read(p.attributes.NORMAL).astype(np.float64)
J = read(p.attributes.JOINTS_0); W = read(p.attributes.WEIGHTS_0); F = read(p.indices).reshape(-1, 3).astype(np.int64)
N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
names = [g.nodes[j].name for j in g.skins[0].joints]
m = trimesh.Trimesh(P, F, process=False)
U = (P[:, 1].max() - P[:, 1].min()) / 0.673   # Abstände relativ zum Zerfleischer
tree = cKDTree(P)
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def smooth(a, r, it):
    idx = tree.query_ball_point(P, r)
    for _ in range(it):
        a = np.array([a[i].mean() for i in idx])
    return a
def cast(o, d):
    loc, ri, _ = m.ray.intersects_location(o, d, multiple_hits=False)
    out = np.full(len(o), np.inf); out[ri] = np.linalg.norm(loc - o[ri], axis=1); return out
# Dicke: Strahlen nach innen (Kegel), Median
t = np.cross(N, [0, 1, 0]); t[np.linalg.norm(t, axis=1) < 1e-3] = [1, 0, 0]
t /= np.linalg.norm(t, axis=1, keepdims=True); b = np.cross(N, t); th = []
for i in range(8):
    a = 2 * np.pi * i / 8; s = np.sin(0.5) * (0.5 + 0.5 * (i % 2))
    d = -N * np.cos(0.5) + (t * np.cos(a) + b * np.sin(a)) * s; d /= np.linalg.norm(d, axis=1, keepdims=True)
    th.append(cast(P + d * 1e-4, d))
T = np.median(np.array(th), axis=0); T[~np.isfinite(T)] = 0.05
# Verdeckung: 24 Strahlen nach außen, Treffer bis 0,07
rng = np.random.default_rng(3); hit = np.zeros(len(P))
for k in range(24):
    d = rng.normal(size=(len(P), 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
    d = np.where((np.einsum('ij,ij->i', d, N) < 0)[:, None], -d, d)
    d = d * 0.7 + N * 0.3; d /= np.linalg.norm(d, axis=1, keepdims=True)
    hit += cast(P + N * 2e-4, d) < 0.07 * (U if profile == 'mauler' else U * 0.6)
ao = 1 - hit / 24
# feine Furchen dazu (Wölbung im kleinen Umkreis)
idx = tree.query_ball_point(P, 0.008 * U)
conv = np.einsum('ij,ij->i', N, P - np.array([P[i].mean(0) for i in idx])) / (0.008 * U)
ao = smooth(ao * (0.7 + 0.3 * ss(-0.15, 0.1, conv)), 0.006 * U, 2)
def weight(prefixes):
    w = np.zeros(len(P))
    for j, n in enumerate(names):
        if any(n.endswith(x) for x in prefixes):
            w += (W * (J == j)).sum(1)
    return w
torso = weight(["Hips", "Spine", "Spine1", "Spine2"]); head = weight(["Head", "HeadTop_End", "Neck", "Jaw"])
if profile == "mauler":
    thin = smooth(ss(0.035, 0.006, T), 0.004, 1)
    belly = torso * ss(0.05, 0.55, N[:, 2]) * ss(0.45, -0.2, N[:, 1]) + 0.6 * ss(0.0, -0.7, N[:, 1]) * (1 - head)
    belly = smooth(np.clip(belly, 0, 1), 0.012, 2) * (1 - ss(0.2, 0.6, thin))
    last = weight(["Head", "HeadTop_End", "Jaw"]) * ss(0.6, 0.25, ao) * ss(*MOUTH_Z, P[:, 2]) * ss(*MOUTH_Y, P[:, 1])
    last = smooth(last, 0.006, 1) * (1 - ss(0.3, 0.7, thin))
elif profile == "seeker":
    ib = read(g.skins[0].inverseBindMatrices).reshape(-1, 4, 4).transpose(0, 2, 1)
    rest = np.array([np.linalg.inv(x)[:3, 3] for x in ib])
    def bone(n): return rest[names.index("mixamorig" + n)]
    tips = np.zeros(len(P))
    for side in ["Left", "Right"]:
        hand, fore = bone(side + "Hand"), bone(side + "ForeArm")
        ax = (hand - fore) / np.linalg.norm(hand - fore)
        hw = weight([side + "Hand"]); along = (P - hand) @ ax
        L = along[hw > 0.5].max()
        tips += hw * ss(0.55 * L, 0.9 * L, along)
        foot, toe = bone(side + "Foot"), bone(side + "ToeBase")
        ax = (toe - foot) / np.linalg.norm(toe - foot)
        tips += weight([side + "ToeBase", side + "Foot"]) * ss(1.0, 1.45, ((P - foot) @ ax) / np.linalg.norm(toe - foot))
    thin = smooth(np.clip(tips, 0, 1), 0.01, 1)
    belly = torso * ss(0.1, 0.7, N[:, 2])
    belly = smooth(np.clip(belly, 0, 1), 0.03, 2)
    hd = bone("Head"); hw = weight(["Head"])
    # Spalt: vorn im Gesicht, schmal um die Mitte, vertieft (wenig freie Sicht nach außen)
    front = ss(SLIT_N[0], SLIT_N[1], N[:, 2]) * ss(SLIT_W, SLIT_W * 0.4, np.abs(P[:, 0] - hd[0]))
    last = hw * front * ss(SLIT_Y[0], SLIT_Y[1], P[:, 1] - hd[1]) * ss(SLIT_Y[3], SLIT_Y[2], P[:, 1] - hd[1])
    last = smooth(np.clip(last * 1.6, 0, 1), 0.004, 1)
else:
    # Ruhehaltung der Knochen aus den inversen Bindematrizen
    ib = read(g.skins[0].inverseBindMatrices).reshape(-1, 4, 4).transpose(0, 2, 1)
    rest = np.array([np.linalg.inv(x)[:3, 3] for x in ib])
    def bone(n): return rest[names.index("mixamorig" + n)]
    tips = np.zeros(len(P))
    for side in ["Left", "Right"]:
        hand, fore = bone(side + "Hand"), bone(side + "ForeArm")
        ax = (hand - fore) / np.linalg.norm(hand - fore)
        along = (P - hand) @ ax            # wie weit hinter dem Handgelenk
        tips += weight([side + "Hand"]) * ss(0.13, 0.2, along)
        foot = bone(side + "Foot"); toe = bone(side + "Toe_End")
        ax = (toe - foot) / np.linalg.norm(toe - foot)
        tips += weight([side + "ToeBase", side + "Toe_End", side + "Foot"]) * ss(0.82, 1.0, ((P - foot) @ ax) / np.linalg.norm(toe - foot))
    thin = smooth(np.clip(tips, 0, 1), 0.01, 1)
    belly = torso * ss(0.1, 0.7, N[:, 2]) + 0.5 * weight(["UpLeg"]) * ss(0.2, 0.8, -N[:, 0] * np.sign(P[:, 0]))
    belly = smooth(np.clip(belly, 0, 1), 0.03, 2)
    eye_y = bone("Head")[1] + 0.03
    last = smooth(weight(["Head", "HeadTop_End"]) * ss(eye_y, eye_y + 0.12, P[:, 1]), 0.02, 2)
C = np.stack([ao, thin, belly, last], 1).astype(np.float32)
print("Punkte", len(P), "Horn", int((thin > 0.3).sum()), "Bauch", int((belly > 0.5).sum()), "Letzter Kanal", int((last > 0.5).sum()))
# COLOR_0 anhängen (vorhandenes ersetzen)
while len(blob) % 4: blob.append(0)
data = C.tobytes()
g.bufferViews.append(BufferView(buffer=0, byteOffset=len(blob), byteLength=len(data), target=34962)); blob += data
g.accessors.append(Accessor(bufferView=len(g.bufferViews) - 1, byteOffset=0, componentType=5126, count=len(C), type="VEC4"))
p.attributes.COLOR_0 = len(g.accessors) - 1
g.buffers[0].byteLength = len(blob); g.buffers[0].uri = None
js = g.to_json().encode(); js += b" " * ((4 - len(js) % 4) % 4)
bb = bytes(blob) + b"\0" * ((4 - len(blob) % 4) % 4)
with open(dst, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bb)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(bb), 0x004E4942)); f.write(bb)
print("gespeichert", dst)
