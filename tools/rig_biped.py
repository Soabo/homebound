# Rechnet einem unbewegten Menschen-Modell (ein Netz, Front +z, Arme hängen, ~2 Einheiten hoch) ein einfaches Skelett ein:
# Root (Becken), Spine, Head, ThighL/R, KneeL/R, ArmL/R. Gewichte nach Lage der Punkte, weiche Übergänge.
# Dazu die Texturen der „Fremden“ in der Reihe des Sammlers (24.12.2026): gleicher Schutzanzug-Schnitt, andere Farbe,
# Beine schmutzig, Schnee auf den Schultern, über dem Gesicht eine blasse Haut statt der Maske.
# Aufruf: python3 tools/rig_biped.py   (Quelle anzug.glb → stranger.glb, stranger_1..4.jpg)
import io, json, struct
import numpy as np, cv2
from PIL import Image
from pygltflib import GLTF2, BufferView, Accessor, Node, Skin

SRC = "assets/models/people/anzug.glb"
DST = "assets/models/people/stranger.glb"
g = GLTF2().load(SRC)
blob = g.binary_blob()


def read(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a.type]
    return np.frombuffer(blob, dt, a.count * n, (bv.byteOffset or 0) + (a.byteOffset or 0)).reshape(a.count, n)


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


prim = g.meshes[0].primitives[0]
P = read(prim.attributes.POSITION).astype(np.float64)
UV = read(prim.attributes.TEXCOORD_0).astype(np.float64)
F = read(prim.indices).reshape(-1, 3).astype(np.int64)
x, y, z = P.T
HIP, KNEE, NECK, SHO, WAIST = -0.16, -0.56, 0.62, 0.5, 0.08
bones = [("Root", -1, [0, HIP, 0]), ("Spine", 0, [0, WAIST, 0]), ("Head", 1, [0, NECK, -0.02])]
for s, n in ((1, "L"), (-1, "R")):   # +x = links der Figur
    bones += [("Thigh" + n, 0, [s * 0.13, HIP, -0.03])]
for s, n in ((1, "L"), (-1, "R")):
    bones += [("Knee" + n, 3 if n == "L" else 4, [s * 0.15, KNEE, -0.05])]
for s, n in ((1, "L"), (-1, "R")):
    bones += [("Arm" + n, 1, [s * 0.24, SHO, -0.02])]
idx = {n: i for i, (n, _, _) in enumerate(bones)}
W = np.zeros((len(P), len(bones)))
lim = np.interp(y, [-0.25, 0.1, 0.35, 0.56], [0.17, 0.205, 0.23, 0.26])
arm = ss(-0.03, 0.03, np.abs(x) - lim) * ss(-0.3, -0.25, y) * ss(0.6, 0.5, y)
arm *= np.where(y < -0.12, ss(0.17, 0.2, np.abs(x)), 1.0)
leg = ss(HIP + 0.12, HIP - 0.1, y) * (1 - arm)
kn = ss(KNEE + 0.09, KNEE - 0.09, y)
for s, n in ((1, "L"), (-1, "R")):
    side = ss(-0.02, 0.02, x * s)
    W[:, idx["Arm" + n]] = arm * (x * s > 0)
    W[:, idx["Thigh" + n]] = leg * side * (1 - kn)
    W[:, idx["Knee" + n]] = leg * side * kn
rest = 1 - W.sum(1)
hd = ss(NECK - 0.05, NECK + 0.06, y)
sp = ss(WAIST - 0.15, WAIST + 0.15, y)
W[:, idx["Head"]] = rest * hd
W[:, idx["Spine"]] = rest * (1 - hd) * sp
W[:, idx["Root"]] = rest * (1 - hd) * (1 - sp)
order = np.argsort(-W, axis=1)[:, :4]
W4 = np.take_along_axis(W, order, 1).astype(np.float32); W4 /= W4.sum(1, keepdims=True)
new = bytearray(blob)


def push(arr, target=None):
    while len(new) % 4:
        new.append(0)
    off = len(new); data = arr.tobytes(); new.extend(data)
    g.bufferViews.append(BufferView(buffer=0, byteOffset=off, byteLength=len(data), target=target))
    return len(g.bufferViews) - 1


g.accessors.append(Accessor(bufferView=push(order.astype(np.uint16), 34962), componentType=5123, count=len(P), type="VEC4"))
prim.attributes.JOINTS_0 = len(g.accessors) - 1
g.accessors.append(Accessor(bufferView=push(W4, 34962), componentType=5126, count=len(P), type="VEC4"))
prim.attributes.WEIGHTS_0 = len(g.accessors) - 1
ibm = []
for n, parent, pos in bones:
    m = np.eye(4, dtype=np.float32); m[:3, 3] = -np.array(pos, np.float32); ibm.append(m.T.ravel())
g.accessors.append(Accessor(bufferView=push(np.array(ibm, np.float32)), componentType=5126, count=len(bones), type="MAT4"))
first = len(g.nodes); acc = len(g.accessors) - 1
for n, parent, pos in bones:
    loc = np.array(pos, float) - (np.array(bones[parent][2], float) if parent >= 0 else 0)
    g.nodes.append(Node(name=n, translation=[float(v) for v in loc], children=[]))
for i, (n, parent, pos) in enumerate(bones):
    if parent >= 0:
        g.nodes[first + parent].children.append(first + i)
mn = next(i for i, nd in enumerate(g.nodes) if nd.mesh == 0)
g.skins.append(Skin(name="stranger", joints=[first + i for i in range(len(bones))], skeleton=first, inverseBindMatrices=acc))
g.nodes[mn].skin = 0
g.scenes[0].nodes.append(first)
# Bilder nicht mit einpacken – die Farben kommen als eigene Dateien
img = g.images[0]; bv = g.bufferViews[img.bufferView]
T = np.array(Image.open(io.BytesIO(blob[bv.byteOffset:bv.byteOffset + bv.byteLength])).convert("RGB"))
g.images, g.textures, g.samplers = [], [], []
m = g.materials[0]
m.pbrMetallicRoughness.baseColorTexture = None; m.pbrMetallicRoughness.metallicRoughnessTexture = None
m.pbrMetallicRoughness.metallicFactor = 0.0
g.buffers[0].byteLength = len(new); g.buffers[0].uri = None
js = g.to_json().encode(); js += b" " * ((4 - len(js) % 4) % 4)
bin_ = bytes(new) + b"\0" * ((4 - len(new) % 4) % 4)
with open(DST, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(bin_), 0x004E4942)); f.write(bin_)

# --- Farben: Lage jedes Bildpunkts am Körper ins Bild rechnen ---
N = 1024
T = cv2.resize(T, (N, N), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
Y = np.full((N, N), -9.0, np.float32); Z = np.zeros((N, N), np.float32)
nrm = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9
UP = np.zeros((N, N), np.float32)
for t in range(len(F)):
    q = np.round(UV[F[t]] * N * 16).astype(np.int32)
    cv2.fillConvexPoly(Y, q, float(y[F[t]].mean()), shift=4)
    cv2.fillConvexPoly(Z, q, float(z[F[t]].mean()), shift=4)
    cv2.fillConvexPoly(UP, q, float(nrm[t, 1]), shift=4)
from scipy.ndimage import distance_transform_edt
near = distance_transform_edt(Y < -5, return_distances=False, return_indices=True)   # über die Ränder hinaus: nächster Punkt
Y, Z, UP = (M[near[0], near[1]] for M in (Y, Z, UP))
hsv = cv2.cvtColor(T, cv2.COLOR_RGB2HSV); S, V = hsv[..., 1], hsv[..., 2]
hands = (np.abs(hsv[..., 0] - 200) < 25) & (S > 0.35)
face = (Y > 0.66) & (Z > 0.02) & ((S > 0.22) | (V < 0.62))
face = cv2.dilate(face.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
face &= (Y > 0.62) & (Z > 0.0)
cloth = ~(face | hands) & (S < 0.22) & (V > 0.55)
shade = np.clip(V / 0.86, 0, 1.08) ** 1.6     # Falten
rng = np.random.default_rng(5)
def noise(sz):
    return cv2.resize(rng.random((sz, sz)).astype(np.float32), (N, N), interpolation=cv2.INTER_CUBIC)
no = 0.5 * noise(24) + 0.3 * noise(70) + 0.2 * noise(260)
dirt = np.clip(ss(-0.45, -1.0, Y) * 0.9 + 0.15, 0, 1) * np.clip(no * 1.7 - 0.25, 0, 1)
snow = np.clip((UP - 0.55) * 3, 0, 1) * (Y > 0.42) * ~face * np.clip(no * 2 - 0.45, 0, 1)
skin = np.array([0.56, 0.52, 0.49]); mud = np.array([0.12, 0.09, 0.065])
for i, col in enumerate([None, (0.23, 0.245, 0.2), (0.2, 0.225, 0.265), (0.3, 0.235, 0.195)], 1):
    A = T.copy()
    c = np.array(col if col else (0.62, 0.61, 0.57))
    A[cloth] = (c * shade[..., None])[cloth]
    if col is None:
        face_i = face & False                      # der im weißen Anzug behält seine Maske
    else:
        face_i = face
    A[hands & (col is not None)] = (skin * 0.8 * np.clip(V / 0.7, 0.6, 1.1)[..., None])[hands & (col is not None)]
    A[face_i] = (skin * (0.82 + 0.3 * no)[..., None])[face_i]
    A = A * (1 - dirt[..., None]) + mud * dirt[..., None]
    A = A * (1 - snow[..., None] * 0.85) + 0.86 * snow[..., None] * 0.85
    Image.fromarray((np.clip(A, 0, 1) * 255).astype(np.uint8)).save("assets/models/people/stranger_%d.jpg" % i, quality=88)
print("fertig", len(P), "Punkte")
