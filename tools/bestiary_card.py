"""Steckbrief-Bild aus einem freigestellten KI-Bild auf weißem Grund (Christian 20.12.2026, Huscher).
Macht die zwei Bilder, die jeder Steckbrief braucht, im Stil der anderen (768x1024, dunkler Grund mit schwachem
Lichtfleck hinter der Figur, feines Korn):  <id>.jpg  und  <id>_unknown.jpg (nur der Umriss, solange man das Wesen nicht kennt).
Aufruf: python3 tools/bestiary_card.py QUELLE.jpg assets/bestiary/<id> [--tint=r,g,b] [--fill=0.86]"""
import sys
import numpy as np
import cv2

src, out = sys.argv[1], sys.argv[2]
tint = (48, 52, 54)
fill = 0.88
hole = 400   # kleinste weiße Insel (Pixel), die noch als Hintergrund gilt; --hole=12, wenn die Figur selbst nichts Weißes hat
for a in sys.argv[3:]:
    if a.startswith("--tint="): tint = tuple(int(x) for x in a[7:].split(","))
    if a.startswith("--hole="): hole = int(a[7:])
    if a.startswith("--fill="): fill = float(a[7:])
W, H = 768, 1024

img = cv2.imread(src)
h, w = img.shape[:2]
# Hintergrund = alles fast Weiße, das mit dem Rand verbunden ist (helle Stellen in der Figur bleiben)
near_white = (img.min(axis=2) > 236).astype(np.uint8)
n, lab = cv2.connectedComponents(near_white, connectivity=4)
border = set(lab[0, :]) | set(lab[-1, :]) | set(lab[:, 0]) | set(lab[:, -1])
border.discard(0)
bg = np.isin(lab, list(border))
# kleine eingeschlossene weiße Inseln (zwischen Fingern, unterm Bauch) gehören auch zum Hintergrund
stats = cv2.connectedComponentsWithStats(near_white, connectivity=4)
for i in range(1, stats[0]):
    if i not in border and stats[2][i, cv2.CC_STAT_AREA] > hole:
        comp = stats[1] == i
        if img[comp].min() > 244:
            bg |= comp
alpha = (~bg).astype(np.float32)
# Kante: einen Pixel einziehen (weißer Saum) und weich machen
alpha = cv2.erode(alpha, np.ones((3, 3), np.uint8), iterations=2)
alpha = cv2.GaussianBlur(alpha, (0, 0), 1.6)
ys, xs = np.where(alpha > 0.5)
x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
pad = 12
x0, y0, x1, y1 = max(x0 - pad, 0), max(y0 - pad, 0), min(x1 + pad, w - 1), min(y1 + pad, h - 1)
fig = img[y0:y1, x0:x1].astype(np.float32)
al = alpha[y0:y1, x0:x1]
s = min(W * fill / fig.shape[1], H * 0.8 / fig.shape[0])
size = (int(fig.shape[1] * s), int(fig.shape[0] * s))
fig = cv2.resize(fig, size, interpolation=cv2.INTER_AREA)
al = cv2.resize(al, size, interpolation=cv2.INTER_AREA)
# an die Stimmung der anderen anpassen: dunkler, etwas kühler, mehr Kontrast
fig = fig / 255.0
fig = np.clip((fig - 0.5) * 1.12 + 0.5, 0, 1) ** 1.3
fig *= np.array([1.0, 0.98, 0.95], np.float32)   # BGR: leicht kühl
fig *= 0.95

def background():
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt(((xx - W * 0.5) / (W * 0.62)) ** 2 + ((yy - H * 0.46) / (H * 0.52)) ** 2)
    glow = np.clip(1.0 - d, 0, 1) ** 1.7
    base = np.array([5, 4, 3], np.float32) / 255.0
    top = np.array(tint[::-1], np.float32) / 255.0
    b = base[None, None, :] + (top - base)[None, None, :] * glow[:, :, None]
    rng = np.random.default_rng(7)
    b += rng.normal(0, 0.006, (H, W, 1)).astype(np.float32)
    return np.clip(b, 0, 1)

ox, oy = (W - size[0]) // 2, int(H * 0.52 - size[1] * 0.5)
def compose(color):
    b = background()
    # weicher Schatten am Boden
    sh = np.zeros((H, W), np.float32)
    cv2.ellipse(sh, (W // 2, oy + size[1] - 10), (int(size[0] * 0.42), 26), 0, 0, 360, 0.55, -1)
    sh = cv2.GaussianBlur(sh, (0, 0), 22)
    b *= (1.0 - sh)[:, :, None]
    reg = b[oy:oy + size[1], ox:ox + size[0]]
    reg[:] = reg * (1 - al[:, :, None]) + color * al[:, :, None]
    return b

cv2.imwrite(out + ".jpg", (compose(fig) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90])
# Umriss: fast schwarz, ganz schwacher heller Rand
dark = np.full_like(fig, 0.0) + np.array([0.022, 0.018, 0.016], np.float32)
b = compose(dark)
edge = cv2.GaussianBlur(al, (0, 0), 5.0) * (1 - al)
reg = b[oy:oy + size[1], ox:ox + size[0]]
reg += edge[:, :, None] * 0.22
cv2.imwrite(out + "_unknown.jpg", (np.clip(b, 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90])
print("ok", size)
