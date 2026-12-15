# Macht den weißen Hintergrund eines Gegenstand-Bildchens durchsichtig (Christian 15.12.: Stofffetzen & Co. hatten Weiß).
# Hintergrund = fast weiße Fläche, die mit dem Bildrand verbunden ist (Weiß im Gegenstand bleibt). Kanten weich,
# Farbe an den Kanten vom Weiß befreit. Aufruf: python3 tools/icon_alpha.py BILD.png [BILD2.png …]  (überschreibt)
import sys
import numpy as np
import cv2
for path in sys.argv[1:]:
    im = cv2.imread(path, cv2.IMREAD_UNCHANGED)
    if im.shape[2] == 3:
        im = cv2.cvtColor(im, cv2.COLOR_BGR2BGRA)
    rgb = im[:, :, :3].astype(np.float32)
    mn = rgb.min(axis=2)
    near = (mn >= 243).astype(np.uint8)
    n, lab = cv2.connectedComponents(near, connectivity=4)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    # weicher Übergang: im Kantenstreifen Deckkraft aus dem Abstand zu Weiß
    ring = cv2.dilate(bg.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
    a = np.ones(mn.shape, np.float32)
    soft = np.clip((255.0 - mn) / 40.0, 0.0, 1.0)
    a[ring] = np.minimum(a[ring], soft[ring])
    a[bg] = 0.0
    a = a * (im[:, :, 3].astype(np.float32) / 255.0)
    # Weiß aus den Kantenfarben herausrechnen
    aa = np.maximum(a, 1e-3)[:, :, None]
    col = (rgb - (1.0 - aa) * 255.0) / aa
    col = np.clip(col, 0, 255)
    out = np.dstack([col, a * 255.0]).astype(np.uint8)
    cv2.imwrite(path, out)
    print(path, "Hintergrund:", int(bg.sum()), "Pixel")
