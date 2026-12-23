# Zeichnet Tierabdrücke (weiß, Deckkraft = Tiefe, Zehen oben) und das Lichtbild der Uhr-Lampe (Christian 23.12.2026).
# Aufruf: python3 -I tools/tracks_gen.py PROJEKTORDNER
import sys, os, numpy as np
from PIL import Image, ImageDraw, ImageFilter
root = sys.argv[1]; S = 4
def ell(d, cx, cy, rx, ry, rot=0.0, v=255):
	t = np.linspace(0, 2 * np.pi, 40); c, s = np.cos(np.radians(rot)), np.sin(np.radians(rot))
	x, y = rx * np.cos(t), ry * np.sin(t)
	d.polygon([((cx + a * c - b * s) * S, (cy + a * s + b * c) * S) for a, b in zip(x, y)], fill=v)
def save(name, w, h, draw, blur=1.6):
	im = Image.new("L", (w * S, h * S), 0); draw(ImageDraw.Draw(im))
	a = im.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur))
	out = Image.new("RGBA", (w, h), (255, 255, 255, 0)); out.putalpha(a)
	out.save(os.path.join(root, "assets/textures/tracks", name + ".png"))
def hare(d):   # ein ganzer Sprung: zwei lange Hinterläufe vorn, zwei runde Vorderpfoten hintereinander dahinter
	ell(d, 38, 52, 13, 34, 5); ell(d, 92, 46, 13, 34, -5)
	ell(d, 38, 24, 9, 9); ell(d, 92, 18, 9, 9)
	ell(d, 62, 148, 10, 14); ell(d, 70, 205, 10, 14)
def deer(d):   # zwei Schalen, vorn spitz, leicht gespreizt, dahinter die Afterklauen
	for sx, r in ((-1, 7), (1, -7)):
		cx = 60 + sx * 21
		pts = [(-15, 60), (-19, 15), (-13, -35), (sx * -8, -82), (9, -40), (17, 10), (14, 60), (0, 72)]
		c, s = np.cos(np.radians(-r)), np.sin(np.radians(-r))
		d.polygon([((cx + x * c - y * s) * S, (100 + x * s + y * c) * S) for x, y in pts], fill=255)
		ell(d, 60 + sx * 24, 200, 6, 9, 0, 150)
def paw(d):    # Fuchs/Wolf: Ballen, vier Zehen, Krallen
	d.polygon([(x * S, y * S) for x, y in ((75, 112), (104, 138), (112, 168), (92, 176), (75, 166), (58, 176), (38, 168), (46, 138))], fill=255)
	for x, y, r in ((36, 98, -14), (58, 58, -5), (92, 58, 5), (114, 98, 14)):
		ell(d, x, y, 14, 23, r); ell(d, x + r * 0.35, y - 34, 3, 8, r, 210)
def bird(d):   # Krähe: drei Zehen vor, eine zurück
	for x0, y0, x1, y1, w in ((60, 118, 60, 14, 9), (60, 118, 18, 42, 9), (60, 118, 102, 42, 9), (60, 118, 63, 205, 8)):
		d.line([(x0 * S, y0 * S), (x1 * S, y1 * S)], fill=255, width=w * S); ell(d, x1, y1, w * .5, w * .5)
	ell(d, 60, 118, 10, 12)
def barefoot(d):   # kleiner nackter Fuß (Zweifel „wet_prints“)
	ell(d, 58, 62, 27, 26, 0); ell(d, 66, 108, 17, 36, 4); ell(d, 60, 164, 20, 24)
	for x, y, r in ((36, 27, 10.5), (55, 20, 7.5), (69, 23, 6.8), (81, 30, 6.2), (90, 41, 5.6)): ell(d, x, y, r, r * 1.12)
def child_hand(d):   # Kinderhand, Finger oben (Beschlag am Fenster)
	ell(d, 100, 150, 38, 40); ell(d, 100, 168, 30, 30)
	for x0, y0, x1, y1, w in ((74, 122, 58, 52, 19), (92, 114, 88, 28, 19), (112, 115, 118, 34, 18.5), (129, 124, 146, 60, 17), (66, 158, 22, 122, 20)):
		d.line([(x0 * S, y0 * S), (x1 * S, y1 * S)], fill=255, width=int(w * S)); ell(d, x1, y1, w / 2, w / 2); ell(d, x0, y0, w / 2, w / 2)
save("barefoot", 120, 200, barefoot, 1.2); save("child_hand", 200, 210, child_hand, 2.0)
save("hare", 130, 225, hare); save("deer", 120, 220, deer); save("paw", 150, 190, paw); save("bird", 120, 220, bird, 1.2)
# Tiefenbilder für shaders/snow_print.gdshader, mit Rand (GROW): R = Profil, G = weiche Mulde (ganzer Umriss), B = Wulst außen herum
from scipy import ndimage as nd
GROW = 1.6
os.makedirs(os.path.join(root, "assets/textures/tracks/depth"), exist_ok=True)
for name in ("boot", "creature_foot", "creature_hand", "mauler_paw", "seeker_foot", "hoof", "hare", "deer", "paw", "bird", "barefoot"):
	a = Image.open(os.path.join(root, "assets/textures/tracks", name + ".png")).convert("RGBA").split()[3]
	w, h = a.size; W, H = int(round(w * GROW)), int(round(h * GROW))
	c = Image.new("L", (W, H), 0); c.paste(a, ((W - w) // 2, (H - h) // 2)); f = np.asarray(c) / 255.0
	k = min(w, h) / 100.0
	close = 7 if name == "boot" else 2.5      # Stiefel: Lücken im Profil gehören mit zur Mulde
	solid = nd.grey_closing(f, size=(max(int(close * 2 * k), 1),) * 2)
	soft = np.clip(nd.gaussian_filter(solid, 2.6 * k) * 1.15, 0, 1)
	prof = nd.gaussian_filter(f, 1.0 * k)
	rim = nd.gaussian_filter(solid, 8.0 * k); rim = np.clip(rim / max(rim.max(), 1e-6) * 1.6, 0, 1)
	edge = np.minimum.reduce(np.meshgrid(np.minimum(np.arange(W), np.arange(W)[::-1]), np.minimum(np.arange(H), np.arange(H)[::-1])))
	rim *= np.clip(edge / (6 * k), 0, 1)
	Image.fromarray((np.dstack([prof, soft, rim]) * 255).astype(np.uint8)).save(os.path.join(root, "assets/textures/tracks/depth", name + ".png"))
# Lichtbild: heller Kern, Reflektor-Ringe, schwacher weiter Rand, Schlieren – wie bei einer echten Lampe
n = 512; y, x = np.mgrid[0:n, 0:n]; X = (x + .5) / n * 2 - 1; Y = (y + .5) / n * 2 - 1
rng = np.random.default_rng(7)
def cloud(k):
	g = Image.fromarray((rng.random((k, k)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC); return np.asarray(g) / 255.0
wob = (cloud(6) - .5) * .022
R = np.maximum(np.hypot(X * 1.02 + .01, Y) + wob, 0.0); A = np.arctan2(Y, X)
core = np.exp(-(R / .27) ** 2.4)
flood = .38 * (1 - np.clip((R - .38) / .57, 0, 1) ** 1.3) * (R < .95)
ring = .07 * np.exp(-((R - .47) / .035) ** 2) + .03 * np.exp(-((R - .60) / .02) ** 2) + .035 * np.exp(-((R - .86) / .045) ** 2)
ring *= .75 + .25 * np.sin(A * 3 + 1.0)
smudge = .80 + .20 * cloud(9) + .10 * (cloud(40) - .5)
L = (core * .62 + flood + ring) * smudge
hole = 1 - .10 * np.exp(-(R / .05) ** 2)      # LED-Chip: Mitte einen Hauch dunkler
L = np.clip(L * hole, 0, 1) * np.clip((.98 - np.hypot(X, Y)) / .22, 0, 1)
warm = np.clip((R - .25) / .6, 0, 1)[..., None]  # Kern kühl-weiß, Rand wärmer
col = L[..., None] * ((1 - warm) * np.array([.97, 1.0, 1.0]) + warm * np.array([1.0, .93, .80]))
os.makedirs(os.path.join(root, "assets/textures/light"), exist_ok=True)
Image.fromarray((np.clip(col, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)).save(os.path.join(root, "assets/textures/light/watch_beam.png"))
