"""Färbt die Farbtextur eines Modells um (Christian 09.12.): gray = entsättigen (dunkle Teile wie Reifen bleiben),
tint = r,g,b,Stärke färbt bunte Lackflächen um. Aufruf: python3 recolor_albedo.py QUELLE ZIEL [--gray 0.9] [--tint 0.95,0.72,0.12,0.85]"""
import sys
import argparse
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("src"); ap.add_argument("dst")
ap.add_argument("--gray", type=float, default=0.0)
ap.add_argument("--tint", type=str, default="")
a = ap.parse_args()
img = np.asarray(Image.open(a.src).convert("RGB")).astype(np.float32) / 255.0
lum = img @ np.array([0.3, 0.59, 0.11], np.float32)
sat = img.max(axis=2) - img.min(axis=2)
def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)
w = smooth(0.08, 0.22, lum)[..., None]
out = img + (lum[..., None] - img) * (a.gray * w)
if a.tint:
    r, g, b, amt = [float(v) for v in a.tint.split(",")]
    paint = smooth(0.08, 0.25, sat)[..., None] * w
    target = np.stack([lum * r, lum * g, lum * b], axis=2) * 1.8
    out = out + (target - out) * (amt * paint)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(a.dst, quality=90)
print("ok", a.dst)
