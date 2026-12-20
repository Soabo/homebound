"""Nimmt die Kauderwelsch-Schrift aus den Texturen der drei Marterl (Christian 20.12.2026: „Entferne bei der Textur bitte das
KI-Gegagel“). Je Modell stehen unten die Stellen im Farbbild (2048²): Rechtecke, in denen Schriftzeichen stehen. Dort werden
die dunklen/farbigen Striche gesucht (kleine zusammenhängende Flecken, die sich vom hellen Grund abheben) und mit dem Grund
zugemalt (cv2.inpaint). Das Marienbild in der Mitte der Holztafel bleibt.
Aufruf: python3 tools/clean_marterl_tex.py EIN.jpg AUS.jpg 1|2|3"""
import sys
import numpy as np
import cv2

# (x0, y0, x1, y1, Schwelle unter Grund, größter Fleck in Pixeln)  – sucht Striche und malt sie zu
# FILL: (x0, y0, x1, y1) – ganze Schriftbänder, in denen Zeichen dicht an dicht stehen: mit der Grundfarbe füllen (weicher Rand)
FILL = {
    1: [(1150, 208, 1388, 254), (1388, 204, 1442, 464)],
    2: [(338, 738, 578, 858)],
    3: [],
}
SPOTS = {
    1: [(1150, 205, 1385, 262, 26, 6000), (1150, 420, 1385, 465, 26, 6000), (1150, 250, 1215, 430, 26, 6000), (1375, 215, 1440, 450, 26, 6000)],
    2: [(330, 735, 565, 865, 22, 5000)],
    3: [(625, 1840, 820, 1978, 30, 1500)],
}
src, dst, which = sys.argv[1], sys.argv[2], int(sys.argv[3])
img = cv2.imread(src)
total = np.zeros(img.shape[:2], np.uint8)
for x0, y0, x1, y1, thr, big in SPOTS[which]:
    reg = img[y0:y1, x0:x1].astype(np.float32)
    lum = reg.mean(axis=2)
    sat = reg.max(axis=2) - reg.min(axis=2)
    ground = cv2.medianBlur(cv2.GaussianBlur(lum, (0, 0), 14).astype(np.uint8), 5).astype(np.float32)
    ground = np.maximum(ground, np.percentile(lum, 70))
    cand = ((lum < ground - thr) | (sat > 70)).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(cand, connectivity=8)
    m = np.zeros_like(cand)
    for i in range(1, n):
        x, y, w, h, area = stats[i]
        # große Flächen, die am Rand des Rechtecks hängen, sind Hintergrund (Nachbarteile im Bild), keine Schrift
        edge = x == 0 or y == 0 or x + w == cand.shape[1] or y + h == cand.shape[0]
        if area <= big and not (edge and area > big * 0.25):
            m[lab == i] = 1
    m = cv2.dilate(m, np.ones((5, 5), np.uint8), iterations=1)
    total[y0:y1, x0:x1] |= m
out = cv2.inpaint(img, total * 255, 6, cv2.INPAINT_TELEA)
rng0 = np.random.default_rng(5)
for x0, y0, x1, y1 in FILL[which]:
    reg = out[y0:y1, x0:x1].astype(np.float32)
    lum = reg.mean(axis=2)
    bright = lum >= np.percentile(lum, 60)
    col = np.median(reg[bright], axis=0)
    # Grund: Farbe des hellen Anteils + große, weiche Flecken und feines Korn (wie Putz/Stein/Papier)
    h, w = lum.shape
    blotch = cv2.GaussianBlur(rng0.normal(0, 1, (h, w)).astype(np.float32), (0, 0), 9) * 22.0
    grain = rng0.normal(0, 2.5, (h, w)).astype(np.float32)
    fill = np.clip(col[None, None, :] + (blotch + grain)[:, :, None], 0, 255)
    # weicher Rand; dunkle Nachbarteile im Bild (nicht Tafel) bleiben, wie sie sind
    keep = (lum < np.percentile(lum, 60) - 70).astype(np.float32)
    keep = cv2.dilate(keep, np.ones((3, 3), np.uint8)) if which != 1 else np.zeros_like(keep)
    a = np.zeros((h, w), np.float32)
    a[3:-3, 3:-3] = 1.0
    a = cv2.GaussianBlur(a, (0, 0), 2.5) * (1.0 - keep)
    out[y0:y1, x0:x1] = (reg * (1 - a[:, :, None]) + fill * a[:, :, None]).astype(np.uint8)
    total[y0:y1, x0:x1] = 0
# leichtes Korn zurückgeben, damit die Stelle nicht glattgebügelt wirkt
rng = np.random.default_rng(3)
noise = rng.normal(0, 2.2, img.shape[:2])[:, :, None]
out = np.where(total[:, :, None] > 0, np.clip(out.astype(np.float32) + noise, 0, 255), out).astype(np.uint8)
cv2.imwrite(dst, out, [cv2.IMWRITE_JPEG_QUALITY, 92])
print(which, "zugemalt: %d Pixel" % int(total.sum()))
