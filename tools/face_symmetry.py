"""Macht ein Gesicht einer KI-Figur ebenmäßiger (Christian 20.12.2026, Stefanie: „Mach ihr Gesicht schöner“).
Die Figuren kommen mit schiefem Gesicht (Augen verschieden groß und versetzt, fleckige Haut). Vorgehen:
  1. das Gesicht von vorn „abfotografieren“ (die nach vorn zeigenden Dreiecke des Kopfes mit ihrer Textur in ein Bild rechnen),
  2. im Bild die bessere Gesichtshälfte spiegeln, Haut glätten,
  3. das Bild zurück auf die Textur rechnen (nur Gesicht, weicher Übergang zu Haar und Hals).
Aufruf: python3 tools/face_symmetry.py EIN.glb AUS.jpg  [--side=-1|1] [--cx=0.0] [--ymin=0.70 --ymax=0.93 --half=0.105] [--brow=0.36] [--debug=ORDNER]
Die Maße sind Datei-Maße des Modells (Höhe -1..1), Gesicht schaut nach +z."""
import sys, io, numpy as np, cv2
from pygltflib import GLTF2
args = {a.split("=")[0].lstrip("-"): a.split("=")[1] for a in sys.argv[3:] if "=" in a}
src, dst = sys.argv[1], sys.argv[2]
side = int(args.get("side", -1)); ymin = float(args.get("ymin", 0.70)); ymax = float(args.get("ymax", 0.93)); half = float(args.get("half", 0.105))
g = GLTF2().load(src); blob = g.binary_blob()
def acc(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a.componentType]; n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a.type]
    return np.frombuffer(blob, dt, count=a.count * n, offset=(bv.byteOffset or 0) + (a.byteOffset or 0)).reshape(a.count, n)
p = g.meshes[0].primitives[0]
P = acc(p.attributes.POSITION).astype(np.float64); UV = acc(p.attributes.TEXCOORD_0).astype(np.float64); F = acc(p.indices).reshape(-1, 3)
im_i = g.images[g.textures[g.materials[p.material].pbrMetallicRoughness.baseColorTexture.index].source]
bv = g.bufferViews[im_i.bufferView]
tex = cv2.imdecode(np.frombuffer(blob, np.uint8, count=bv.byteLength, offset=bv.byteOffset or 0), cv2.IMREAD_COLOR)
TH, TW = tex.shape[:2]
head = P[P[:, 1] > ymin]
cx = float(np.median(head[head[:, 2] > np.percentile(head[:, 2], 70)][:, 0]))      # Mitte der Gesichtsfront
if "cx" in args:
    cx = float(args["cx"])                                                         # Mitte zwischen den Augen von Hand (im Bild nachmessen)
tri = P[F]
nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); nrm /= (np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-12)
cen = tri.mean(axis=1)
sel = (nrm[:, 2] > 0.25) & (cen[:, 1] > ymin) & (cen[:, 1] < ymax) & (np.abs(cen[:, 0] - cx) < half) & (cen[:, 2] > np.percentile(head[:, 2], 45))
fs = np.where(sel)[0]
print("Gesichtsmitte x=%.3f, Dreiecke im Gesicht: %d" % (cx, len(fs)))
R = 512
def to_px(x, y):
    return (x - (cx - half)) / (2 * half) * (R - 1), (ymax - y) / (ymax - ymin) * (R - 1)
def bary_raster(a, b, c, w, h):
    """Pixel im Dreieck + baryzentrische Gewichte."""
    x0 = max(int(np.floor(min(a[0], b[0], c[0]))), 0); x1 = min(int(np.ceil(max(a[0], b[0], c[0]))), w - 1)
    y0 = max(int(np.floor(min(a[1], b[1], c[1]))), 0); y1 = min(int(np.ceil(max(a[1], b[1], c[1]))), h - 1)
    if x1 < x0 or y1 < y0: return None
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-9: return None
    w0 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
    w1 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
    w2 = 1 - w0 - w1
    m = (w0 >= -0.002) & (w1 >= -0.002) & (w2 >= -0.002)
    return xs[m], ys[m], w0[m], w1[m], w2[m]
# 1. von vorn abfotografieren
front = np.zeros((R, R, 3), np.float32); zbuf = np.full((R, R), -1e9); cover = np.zeros((R, R), bool)
for f in fs:
    v = P[F[f]]; uv = UV[F[f]]
    pa = [to_px(v[k, 0], v[k, 1]) for k in range(3)]
    r = bary_raster(pa[0], pa[1], pa[2], R, R)
    if r is None: continue
    xs, ys, w0, w1, w2 = r
    z = w0 * v[0, 2] + w1 * v[1, 2] + w2 * v[2, 2]
    u = (w0 * uv[0, 0] + w1 * uv[1, 0] + w2 * uv[2, 0]) * (TW - 1); t = (w0 * uv[0, 1] + w1 * uv[1, 1] + w2 * uv[2, 1]) * (TH - 1)
    ok = z > zbuf[ys, xs]
    xs, ys, u, t, z = xs[ok], ys[ok], u[ok], t[ok], z[ok]
    front[ys, xs] = tex[np.clip(t.round().astype(int), 0, TH - 1), np.clip(u.round().astype(int), 0, TW - 1)]
    zbuf[ys, xs] = z; cover[ys, xs] = True
# Lücken schließen
hole = (~cover).astype(np.uint8)
front8 = cv2.inpaint(front.astype(np.uint8), hole, 4, cv2.INPAINT_TELEA)
# 2. bessere Hälfte spiegeln (side -1 = die Hälfte bei kleinerem x), Haut glätten
mid = R // 2
halfimg = front8[:, :mid] if side < 0 else front8[:, mid:]
mirror = np.concatenate([halfimg, halfimg[:, ::-1]], axis=1) if side < 0 else np.concatenate([halfimg[:, ::-1], halfimg], axis=1)
# nur von den Brauen abwärts spiegeln – darüber liegt der Scheitel, der gespiegelt ein Dach auf die Stirn malt
top = float(args.get("brow", 0.36))            # Anteil der Bildhöhe, ab dem gespiegelt wird
rows = np.clip((np.arange(R) / (R - 1) - (top - 0.05)) / 0.1, 0, 1)[:, None, None] * 0.9
fixed = (mirror * rows + front8 * (1 - rows)).astype(np.uint8)
soft = cv2.bilateralFilter(fixed, 11, 30, 9)
detail = np.clip((soft.astype(np.float32).mean(axis=2) - fixed.astype(np.float32).mean(axis=2) - 8) / 22, 0, 1)[:, :, None]   # Augen, Brauen, Mund
fixed = (soft * (1 - detail) + fixed * detail).astype(np.uint8)
if "debug" in args:
    cv2.imwrite(args["debug"] + "/front_vorher.png", front8); cv2.imwrite(args["debug"] + "/front_nachher.png", fixed)
# 3. zurück auf die Textur
out = tex.astype(np.float32).copy()
n_tex = 0
for f in fs:
    v = P[F[f]]; uv = UV[F[f]]
    ta = [(uv[k, 0] * (TW - 1), uv[k, 1] * (TH - 1)) for k in range(3)]
    r = bary_raster(ta[0], ta[1], ta[2], TW, TH)
    if r is None: continue
    xs, ys, w0, w1, w2 = r
    x = w0 * v[0, 0] + w1 * v[1, 0] + w2 * v[2, 0]; y = w0 * v[0, 1] + w1 * v[1, 1] + w2 * v[2, 1]
    px, py = to_px(x, y)
    col = fixed[np.clip(py.round().astype(int), 0, R - 1), np.clip(px.round().astype(int), 0, R - 1)].astype(np.float32)
    # weicher Rand zum Haar/Hals hin
    ex = np.clip((half - np.abs(x - cx)) / (half * 0.35), 0, 1); ey = np.clip(np.minimum(y - ymin, ymax - y) / ((ymax - ymin) * 0.12), 0, 1)
    a = (ex * ey)[:, None]
    out[ys, xs] = out[ys, xs] * (1 - a) + col * a
    n_tex += len(xs)
cv2.imwrite(dst, out.astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])
print("Texturpunkte neu: %d" % n_tex)
