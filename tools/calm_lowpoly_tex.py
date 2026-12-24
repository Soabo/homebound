# Beruhigt die Farbe von Modellen aus bake_lowpoly.py (Christian 24.12.2026: der Busch zerfiel aus der Nähe in bunte Dreiecke).
# Dort hat jedes Dreieck einen eigenen Platz im Bild; traf es im Original zufällig ein braunes oder helles Blatt, war das ganze
# Dreieck braun oder hell. Hier wird der Durchschnitt jedes Dreiecks an den seiner Nachbarn angeglichen (die Zeichnung darin
# bleibt), dazu wahlweise matter und dunkler. Das Bild wird im GLB ersetzt – danach in Godot neu importieren.
# Aufruf: python3 -I tools/calm_lowpoly_tex.py DATEI.glb [ANGLEICHEN 0..1=0.85] [SÄTTIGUNG=1] [HELLIGKEIT=1]
import sys, json, struct, io
import numpy as np
from PIL import Image
f = sys.argv[1]
even = float(sys.argv[2]) if len(sys.argv) > 2 else 0.85
sat = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
val = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
b = open(f, "rb").read()
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n]); blob = b[20 + n + 8:]


def read(i):
	a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
	dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a["componentType"]]
	k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
	off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
	return np.frombuffer(blob, dt, a["count"] * k, off).reshape(-1, k)


p = j["meshes"][0]["primitives"][0]
P = read(p["attributes"]["POSITION"]); UV = read(p["attributes"]["TEXCOORD_0"]).astype(float); F = read(p["indices"]).reshape(-1, 3)
im = j["images"][0]; iv = j["bufferViews"][im["bufferView"]]
img = np.asarray(Image.open(io.BytesIO(blob[iv.get("byteOffset", 0):iv.get("byteOffset", 0) + iv["byteLength"]])).convert("RGB")).astype(np.float32)
H, W = img.shape[:2]
# Pixel je Dreieck (mit 1–2 Pixeln Rand, damit die Verkleinerungen des Bildes keine Fremdfarbe ziehen)
owner = np.full((H, W), -1, np.int32); score = np.full((H, W), -9.0, np.float32)
T = UV[F] * [W, H]
for t, tri in enumerate(T):
	x0, y0 = np.floor(tri.min(0) - 2).astype(int); x1, y1 = np.ceil(tri.max(0) + 2).astype(int)
	x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, W), min(y1, H)
	gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
	(ax, ay), (bx, by), (cx, cy) = tri
	det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
	if abs(det) < 1e-6: continue
	u = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / det; v = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / det
	size = max(np.ptp(tri[:, 0]), np.ptp(tri[:, 1]), 1.0)
	inside = np.minimum(np.minimum(u, v), 1 - u - v) * size   # ungefähr Pixel bis zum Rand
	s = score[y0:y1, x0:x1]; o = owner[y0:y1, x0:x1]
	m = (inside > -2.2) & (inside > s)
	s[m] = inside[m]; o[m] = t
nt = len(F); flat = owner.ravel(); good = flat >= 0; core = good & (score.ravel() > 0.3)
cnt = np.bincount(flat[core], minlength=nt).astype(np.float32)
mean = np.stack([np.bincount(flat[core], img.reshape(-1, 3)[core, c], minlength=nt) for c in range(3)], 1) / np.maximum(cnt, 1)[:, None]
# Nachbarn über gemeinsame Ecken; Median statt Mittel, damit Ausreißer nicht abfärben
key = np.round(P / np.ptp(P, 0).max() * 1e4).astype(np.int64)
_, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1); VF = inv[F]
at = [[] for _ in range(VF.max() + 1)]
for t, vs in enumerate(VF):
	for q in vs: at[q].append(t)
goal = mean.copy()
for _ in range(2):
	new = goal.copy()
	for t, vs in enumerate(VF):
		ring = np.unique(np.concatenate([at[q] for q in vs]))
		ring = ring[cnt[ring] > 0]
		if len(ring) > 2: new[t] = np.median(goal[ring], 0)
	goal = new
gain = (mean + (goal - mean) * even + 2.0) / (mean + 2.0)
out = img.reshape(-1, 3).copy()
out[good] = out[good] * gain[flat[good]]
l = out @ np.array([0.299, 0.587, 0.114], np.float32)
out = (l[:, None] + (out - l[:, None]) * sat) * val
rest = goal[cnt > 0].mean(0); rl = rest @ [0.299, 0.587, 0.114]
out[~good] = (rl + (rest - rl) * sat) * val      # Lücken zwischen den Dreiecken: Durchschnittsfarbe statt Schwarz
bio = io.BytesIO(); Image.fromarray(np.clip(out, 0, 255).astype(np.uint8).reshape(H, W, 3)).save(bio, "PNG"); png = bio.getvalue()
# alle Stücke der Reihe nach neu zusammensetzen, das Bild ausgetauscht
im["mimeType"] = "image/png"
blob2 = b""
for v in j["bufferViews"]:
	data = png if v is iv else blob[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
	v["byteOffset"] = len(blob2); v["byteLength"] = len(data)
	blob2 += data; blob2 += b"\0" * (-len(blob2) % 4)
j["buffers"][0]["byteLength"] = len(blob2)
js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
open(f, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob2)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob2), b"BIN\0") + blob2)
print(f, "Dreiecke", nt, "größte Abweichung vorher", np.abs(mean - goal).max().round(), "nachher", np.abs((goal - mean) * (1 - even)).max().round())
