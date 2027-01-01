"""Gezeichnete Waldbilder nach Christians Fotos vom 01.01.2027: kahles Buchengezweig, Brombeerranke (Laubboden und Buchenrinde: textures_forest_photo_0101.py).
Aufruf: python3 tools/textures_forest_0101.py LAUBFOTO REPO-ORDNER   (Farben der Blätter kommen aus dem Foto)"""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
photo, repo = sys.argv[1], sys.argv[2]
rng = np.random.default_rng(101)
G = repo + '/assets/textures/ground/'; P = repo + '/assets/textures/gen/'
N = 1024

def palette():
    im = np.asarray(Image.open(photo).convert('RGB').crop((500, 1050, 2200, 1449)).filter(ImageFilter.GaussianBlur(2))).reshape(-1, 3).astype(float)
    r, g, b = im.T
    ok = (r > g * 1.18) & (r > 60) & (r < 205) & (b < r * 0.9)          # nur Laub, kein Schnee, kein Grün
    im = im[ok][:, :]
    # das Foto liegt im blauen Schattenlicht: zurück auf Tageslicht (kupferrot bis hellbraun), Ausreißer zähmen
    im = im * np.array([1.06, .86, .60]); m = im.mean(0); im = m + (im - m) * .8
    return np.clip(im[rng.integers(0, len(im), 4000)], 18, 190)

def leaf(L, col):
    """Ein Buchenblatt (Farbe+Alpha, Höhe), L = Länge in Pixeln"""
    S = 3; n = int(L * 1.15) * S; y, x = np.mgrid[0:n, 0:n] / n * 2 - 1
    t = (x + 1) / 2; w = 0.62 * np.sin(np.pi * np.clip(t, 0, 1) ** 0.85) ** 0.8 * rng.uniform(.8, 1.05)
    wav = 1 + 0.035 * np.sin(t * 46); bend = rng.uniform(-.14, .14) * np.sin(np.pi * t); v = y - bend
    inside = np.abs(v) < w * wav
    mid = np.exp(-(v / 0.022) ** 2); side = np.exp(-((((t * 7.5 - np.abs(v) * 1.5) % 1) - .5) / 0.09) ** 2) * (np.abs(v) < w * .93)
    curl = rng.uniform(-.5, .5) * v / (w + .05) + rng.uniform(.0, .35) * (np.abs(v) / (w + .05)) ** 2
    lum = 1 + .20 * mid - .13 * side + .24 * curl + rng.normal(0, .03, v.shape)
    rim = np.clip((w * wav - np.abs(v)) / .07, 0, 1); lum *= .78 + .22 * rim
    c = np.clip(col[None, None] * lum[..., None], 0, 255)
    h = np.clip(.45 + .30 * curl + .12 * mid - .07 * side, 0, 1) * (.35 + .65 * rim)
    a = inside * 255
    rgba = Image.fromarray(np.dstack([c, a]).astype('uint8')); hh = Image.fromarray((h * 255).astype('uint8'))
    ang = rng.uniform(0, 360); k = int(L * 1.15)
    return rgba.rotate(ang, Image.BICUBIC).resize((k, k), Image.LANCZOS), hh.rotate(ang, Image.BICUBIC).resize((k, k), Image.LANCZOS)

def twigs():
    """Kahler Zweigfächer einer Buche: unten Mitte entspringend, fein verästelt, ein paar Blätter hängen noch"""
    S = 2; M = N * S; im = Image.new('RGBA', (M, M), (122, 100, 86, 0)); d = ImageDraw.Draw(im); pal = palette()
    def grow(x, y, a, ln, w, dep):
        if dep == 0 or ln < 12 * S: return
        n = 5; px, py = x, y
        for i in range(n):
            a += rng.normal(0, .07); nx, ny = px + np.cos(a) * ln / n, py - np.sin(a) * ln / n
            ww = max(w * (1 - .35 * i / n), 2.6 * S); t = rng.uniform(.85, 1.15)
            red = np.clip(1 - w / (16 * S), 0, 1); c = (np.array([112, 104, 94]) * (1 - red) + np.array([116, 94, 80]) * red) * t
            d.line([px, py, nx, ny], fill=tuple(c.astype(int)) + (255,), width=int(round(ww)))
            px, py = nx, ny
            if i > 0:
                sd = 1 if (i + dep) % 2 else -1
                grow(px, py, a + sd * rng.uniform(.38, .75), ln * rng.uniform(.42, .62), w * .55, dep - 1)
        grow(px, py, a + rng.normal(0, .15), ln * .62, w * .7, dep - 1)
        if dep <= 2 and rng.random() < .02:
            L = rng.uniform(30, 46) * S; lf, _ = leaf(L, pal[rng.integers(len(pal))] * 1.1); im.paste(lf, (int(px - lf.size[0] / 2), int(py)), lf)
    for a in (1.57, 1.22, 1.95, .86, 2.3): grow(M / 2, M - 4, a + rng.normal(0, .06), M * (.42 - .1 * abs(a - 1.57)), 8 * S, 4)
    out = im.resize((N, N), Image.LANCZOS)
    return bleed(out)

def bleed(im):
    a = np.asarray(im).astype(float); rgb, al = a[..., :3], a[..., 3:]; w = al / 255; c, ws = rgb * w, w.copy()
    acc, tot = c.copy(), ws.copy()
    for r in (2, 6, 18, 50):
        b = np.dstack([gaussian_filter(c[..., k], r) for k in range(3)]); bw = gaussian_filter(ws[..., 0], r)[..., None]
        m = tot < .02; fill = b / np.maximum(bw, 1e-5); good = m & (bw > 1e-4); acc = np.where(good, fill, acc); tot = np.where(good, 1, tot)
    rgb2 = np.where(w > .5, rgb, np.where(tot > .02, acc / np.where(tot < 1, np.maximum(tot, .02), 1), rgb[w[..., 0] > .9].mean(0)))
    return Image.fromarray(np.dstack([np.clip(rgb2, 0, 255), al]).astype('uint8'))

def bramble():
    """Brombeerranke im Winter: dunkelgrüne, dreizählige Blätter an bogigen, rötlichen Ranken"""
    S = 2; M = N * S; im = Image.new('RGBA', (M, M), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    def blade(L):
        n = int(L * 1.1); y, x = np.mgrid[0:n, 0:n] / n * 2 - 1; t = (x + 1) / 2; w = .66 * np.sin(np.pi * np.clip(t, 0, 1) ** .75) ** .85 * (1 + .09 * ((t * 15) % 1))
        mid = np.exp(-(y / .03) ** 2); sv = np.exp(-((((t * 6 - np.abs(y) * 1.4) % 1) - .5) / .12) ** 2)
        col = np.array([52., 88, 44]) * rng.uniform(.75, 1.25) + (np.array([40, 8, 6]) if rng.random() < .18 else 0)
        lum = (1 + .35 * mid - .2 * sv + .18 * y * rng.choice([-1, 1]))[..., None]
        return Image.fromarray(np.dstack([np.clip(col * lum, 0, 255), (np.abs(y) < w) * 255]).astype('uint8'))
    for _ in range(9):
        x, y, a = M / 2 + rng.normal(0, 90 * S), M - 2, rng.uniform(.5, 2.64); pts = []
        for i in range(26):
            a += (-.055 if a < 1.57 else .055) * rng.uniform(.4, 1.6); x += np.cos(a) * 34 * S; y -= np.sin(a) * 34 * S * .8; pts.append((x, y))
        d.line(pts, fill=(104, 62, 48, 255), width=5 * S)
        for i in range(3, 26, 3):
            px, py = pts[i]; base = rng.uniform(0, 360); L = rng.uniform(64, 104) * S
            for off in (-62, 62, 0):
                b = blade(L * (1 if off == 0 else .8)); c = Image.new('RGBA', (b.size[0] * 2,) * 2, (0, 0, 0, 0)); c.paste(b, (b.size[0], b.size[1] // 2)); c = c.rotate(base + off, Image.BICUBIC)
                im.paste(c, (int(px - c.size[0] / 2), int(py - c.size[1] / 2)), c)
    return bleed(im.resize((N, N), Image.LANCZOS))

def fir():
    """Zweig einer jungen Tanne/Fichte (oben, liegt längs: links der Stamm) und darunter der aufrechte Leittrieb"""
    S = 2; M = N * S; im = Image.new('RGBA', (M, M), (40, 62, 34, 0)); d = ImageDraw.Draw(im)
    def shoot(x, y, a, ln, w, need, side_only=True):
        n = max(int(ln / (3.4 * S)), 3)
        for i in range(n):
            t = i / n; px, py = x + np.cos(a) * ln * t, y + np.sin(a) * ln * t
            for sd in (-1, 1):
                na = a + sd * rng.uniform(.75, 1.15); L = need * (1 - .45 * t) * rng.uniform(.8, 1.15); g = rng.uniform(.72, 1.22) * (1.15 if t > .7 else 1)
                d.line([px, py, px + np.cos(na) * L, py + np.sin(na) * L], fill=(int(58 * g), int(92 * g), int(50 * g), 255), width=int(2.6 * S))
        d.line([x, y, x + np.cos(a) * ln, y + np.sin(a) * ln], fill=(122, 104, 66, 255), width=int(w))
    cy = .375 * M; L0 = M * .96
    order = []
    for k in range(13):
        t = .07 + .86 * k / 13; reach = M * .36 * (1 - t) ** .75 * (.55 + .45 * min(t / .25, 1))
        for sd in (-1, 1): order.append((t, sd, reach * rng.uniform(.85, 1.1)))
    for t, sd, reach in order:
        x, a = t * L0, sd * rng.uniform(.62, .85); shoot(x, cy, a, reach, 3 * S, 21 * S)
        for q in (.32, .55, .75):
            if reach * (1 - q) > 26 * S:
                for s2 in (-1, 1): shoot(x + np.cos(a) * reach * q, cy + np.sin(a) * reach * q, a + s2 * .75, reach * (1 - q) * .62, 2 * S, 17 * S)
    shoot(0, cy, 0, L0, 7 * S, 24 * S)
    shoot(0, .885 * M, 0, L0, 9 * S, 52 * S)
    return bleed(im.resize((N, N), Image.LANCZOS))

fir().save(P + 'fir_young.png', optimize=True); twigs().save(P + 'beech_twigs.png', optimize=True); bramble().save(P + 'bramble.png', optimize=True)
