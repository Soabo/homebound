"""Färbt die roten Christbaumkugeln um (Christian 23.12.2026: „Färbe sie selbst ein“): Nur das Rot wird ersetzt, Gold (Kappe, Ranken) bleibt.
Aufruf: python3 -I tools/recolor_ball.py QUELLE.jpg ZIEL.jpg R,G,B [--dark-gold]   (R,G,B 0..1; --dark-gold: auch die Ranken fast schwarz)"""
import sys, numpy as np
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32) / 255
c = np.array([float(x) for x in sys.argv[3].split(",")], np.float32)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
red = np.clip((r - np.maximum(g, b * .9)) / np.maximum(r, .05) * 2.2 - .75, 0, 1) * (g < r * .62)   # rot, nicht gold
lum = a.max(axis=2, keepdims=True) / .78
out = a * (1 - red[..., None]) + c * np.clip(lum, .2, 1.15) * red[..., None]
if "--dark-gold" in sys.argv: out = out * (1 - (1 - red[..., None]) * .82)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(sys.argv[2], quality=92)
