# Zerfleischer-Haut nahtlos machen (Christian 08.12.: Kanten der Kachel waren als Linien über Kopf und Rücken zu sehen).
# Aufruf: python3 -I tools/textures_prep5.py PROJEKTORDNER   (überschreibt assets/textures/creatures/mauler_skin_*)
import sys
import numpy as np, cv2
from PIL import Image
base = sys.argv[1] + '/assets/textures/creatures/mauler_skin_'
S = 1024
def make_tileable(a, feather=0.18, seed=7):
    r = np.roll(np.roll(a, S // 2, 0), S // 2, 1)
    yy, xx = np.mgrid[0:S, 0:S] / (S - 1.0)
    d = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
    noise = cv2.GaussianBlur(np.random.default_rng(seed).random((S, S)).astype(np.float32), (0, 0), 18)
    noise = (noise - noise.mean()) / (noise.std() + 1e-6) * 0.04
    m = np.clip((d + noise - 0.08) / feather, 0, 1)[..., None]
    return a * m + r * (1 - m)
def load(n):
    return np.asarray(Image.open(base + n + '.jpg').convert('RGB').resize((S, S), Image.LANCZOS), np.float32) / 255.0
def save(a, n, q):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(base + n + '.jpg', quality=q)
c = make_tileable(load('color')); save(c, 'color', 90)
save(make_tileable(load('rough')), 'rough', 90)
h = cv2.GaussianBlur(c[..., 0] * 0.3 + c[..., 1] * 0.59 + c[..., 2] * 0.11, (0, 0), 1.2)
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 5.0; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 5.0
n = np.dstack([-gx, gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
save(n * 0.5 + 0.5, 'normal', 92)
