# Rinden-Texturen (Christian 17.12., KI-Bilder): Die Bilder zeigen die Kachel 2×2 (Totholz 4×2) nebeneinander.
# Eine Kachel ausschneiden, nahtlos machen (die Kiefer hatte eine sichtbare Querkante), Normalen + Rauheit aus der Helligkeit.
# Aufruf: python3 -I tools/textures_prep_bark.py PROJEKT BIRKE KIEFER FICHTE BUCHE TOTHOLZ
import sys
import numpy as np, cv2
from PIL import Image

PROJ = sys.argv[1]
SRC = dict(zip(["birch", "pine", "spruce", "beech", "dead"], sys.argv[2:7]))
OUT = PROJ + "/assets/textures/ground/bark_"


def tileable(a, feather=0.16, seed=1):
	h, w = a.shape[:2]
	r = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
	yy, xx = np.mgrid[0:h, 0:w]
	d = np.minimum(np.minimum(xx / (w - 1.0), 1 - xx / (w - 1.0)), np.minimum(yy / (h - 1.0), 1 - yy / (h - 1.0)))
	rng = np.random.default_rng(seed)
	noise = cv2.GaussianBlur(rng.random((h, w)).astype(np.float32), (0, 0), 16)
	noise = (noise - noise.mean()) / (noise.std() + 1e-6) * 0.035
	m = np.clip((d + noise - 0.06) / feather, 0, 1)[..., None]
	return a * m + r * (1 - m)


def normal(hgt, strength):
	gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * strength
	gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * strength
	n = np.dstack([-gx, gy, np.ones_like(hgt)])
	n /= np.linalg.norm(n, axis=2, keepdims=True)
	return n * 0.5 + 0.5


def save(a, path, q):
	Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(path, quality=q)


for name, path in SRC.items():
	img = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0
	tw = 512 if name == "dead" else 1024
	tile = img[:1024, :tw]
	# Totholz: senkrechte Kachel 512 × 1024 – die Querkante bei 1024 ist echt, also nur senkrecht weichzeichnen
	# nur überblenden, wo die Kachelkante wirklich springt (sonst entstehen Doppelbilder)
	g = tile.mean(2)
	seam_h = abs(g[:, 0] - g[:, -1]).mean() / (abs(np.diff(g, axis=1)).mean() + 1e-6)
	seam_v = abs(g[0] - g[-1]).mean() / (abs(np.diff(g, axis=0)).mean() + 1e-6)
	t = tileable(tile, seed=len(name)) if max(seam_h, seam_v) > 1.5 else tile
	if tw != 1024:
		t = cv2.resize(t, (1024, 1024), interpolation=cv2.INTER_CUBIC)   # Seitenverhältnis gleicht uv1_scale aus
	luma = t[..., 0] * 0.3 + t[..., 1] * 0.59 + t[..., 2] * 0.11
	h = cv2.GaussianBlur(luma, (0, 0), 1.3)
	save(t, OUT + name + "_color.jpg", 90)
	save(normal(h, 6.0), OUT + name + "_normal.jpg", 92)
	save(np.dstack([0.55 + (1 - h) * 0.4] * 3), OUT + name + "_rough.jpg", 88)
	print(name, "ok")
