# Fleckerlteppich (bayerischer Flickenteppich): Querstreifen aus gerissenen Stoffstreifen, Leinen-Kette, Randstreifen.
import numpy as np, cv2, sys
W, H = 1024, 1024           # x = Breite (Kette läuft in y), y = Länge
rng = np.random.default_rng(1983)
img = np.zeros((H, W, 3), np.float32)
pal = np.array([[0.55,0.18,0.14],[0.70,0.52,0.30],[0.25,0.30,0.42],[0.78,0.72,0.60],[0.35,0.40,0.25],
                [0.60,0.30,0.22],[0.45,0.42,0.40],[0.85,0.80,0.68],[0.20,0.22,0.30],[0.65,0.45,0.20]])
# Grundfarbe je Schussreihe (eine Reihe ~ 6 px), Flicken wechseln alle paar Zentimeter
row_h = 6
y = 0
band_col = pal[3]; band_left = 0
border = 70
while y < H:
    if band_left <= 0:
        # breite Ränder am Anfang/Ende in Dunkelrot, sonst bunte Bänder
        if y < border or y > H - border:
            band_col = np.array([0.42,0.12,0.10]); band_left = 3
        elif rng.random() < 0.18:
            band_col = pal[3] * rng.uniform(0.9, 1.05); band_left = rng.integers(2, 5)   # helle Trennstreifen
        else:
            band_col = pal[rng.integers(0, len(pal))]; band_left = rng.integers(4, 14)
    band_left -= 1
    x = 0
    while x < W:
        seg = int(rng.integers(40, 220))
        c = band_col * rng.uniform(0.82, 1.12) + rng.normal(0, 0.03, 3)
        if rng.random() < 0.12:
            c = pal[rng.integers(0, len(pal))] * 0.95   # einzelner andersfarbiger Fleck
        img[y:y+row_h, x:x+seg] = c
        x += seg
    y += row_h
# Webstruktur: Schussfäden wölben sich zwischen den Kettfäden (Kette alle 12 px)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
weft = 0.75 + 0.25 * np.abs(np.sin(np.pi * (yy % row_h) / row_h))
warp_phase = ((xx // 12) + (yy // row_h)) % 2
bump = 0.88 + 0.12 * np.abs(np.sin(np.pi * (xx % 12) / 12.0)) * (0.7 + 0.3 * warp_phase)
fib = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 1.2) * 0.06
shade = weft * bump + fib
img *= shade[..., None]
# leichte Abnutzung in der Mitte (Laufweg), Flecken
wear = np.exp(-(((xx - W*0.55)/(W*0.3))**2 + ((yy - H*0.5)/(H*0.45))**2)) * 0.12
img = img * (1 - wear[..., None]) + wear[..., None] * 0.55
# Kettfaden-Ränder (Leinen) links/rechts
img[:, :10] = np.array([0.78,0.72,0.60]) * shade[:, :10, None]
img[:, -10:] = np.array([0.78,0.72,0.60]) * shade[:, -10:, None]
out = np.clip(img * 255, 0, 255).astype(np.uint8)[..., ::-1]
cv2.imwrite(sys.argv[1] + "/rug_fleckerl_color.jpg", out, [cv2.IMWRITE_JPEG_QUALITY, 90])
# Normalenkarte aus der Höhe (Schuss-Wölbung)
h = cv2.GaussianBlur(shade, (0, 0), 0.8)
gx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3) * 2.0
gy = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3) * 2.0
n = np.dstack([-gx, -gy, np.ones_like(h)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
nm = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
cv2.imwrite(sys.argv[1] + "/rug_fleckerl_normal.jpg", nm[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 92])
print("ok")
