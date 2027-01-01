"""Gesprungene Fensterscheibe, zwei Stufen (Christian 01.01.2027: „Der Sprung sieht nicht gut aus“), Brandzeichen im Hof und Bildchen der Scheibe.
Aufruf: python3 tools/textures_glass_0101.py REPO"""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
R = sys.argv[1] + '/assets/'; G = R + 'textures/gen/'; rng = np.random.default_rng(5); N = 1024; S = 3

def walk(p, a, ln, jit, step=16):
    pts = [p]; drift = 0.0
    while ln > 0:
        drift = drift * .6 + rng.normal(0, jit); s = step * rng.uniform(.5, 1.6) * S
        p = (p[0] + np.cos(a + drift) * s, p[1] + np.sin(a + drift) * s); pts.append(p); ln -= s / S
        if rng.random() < .1: a += rng.normal(0, .22)
    return pts

def cracks(hits):
    M = N * S; fine = Image.new('L', (M, M)); d = ImageDraw.Draw(fine); facets = Image.new('L', (M, M)); fd = ImageDraw.Draw(facets)
    def line(pts, w0, w1, v):
        n = len(pts)
        for i in range(n - 1):
            t = i / max(n - 1, 1); d.line([pts[i], pts[i + 1]], fill=int(v * (1 - .55 * t) * rng.uniform(.55, 1.0)), width=max(int((w0 + (w1 - w0) * t) * S), 1))
    for (cx, cy, rays, reach) in hits:
        c = (cx * M, cy * M); R0 = []
        for k in range(rays):
            a = 2 * np.pi * (k + rng.uniform(-.32, .32)) / rays; ln = reach * N * rng.choice([.35, .6, 1.0, 1.5], p=[.25, .3, .3, .15]) * rng.uniform(.8, 1.15)
            st = (c[0] + np.cos(a) * 9 * S, c[1] + np.sin(a) * 9 * S); pts = walk(st, a, ln, .09); line(pts, 2.0, .6, 235); R0.append((a, pts))
            if rng.random() < .55 and len(pts) > 8:   # Gabelung
                i = rng.integers(4, len(pts) - 2); line(walk(pts[i], a + rng.choice([-1, 1]) * rng.uniform(.3, .7), ln * rng.uniform(.25, .5), .1), 1.3, .5, 190)
        R0.sort(key=lambda q: q[0])
        for ring in (26, 52, 92, 150):   # Bruchstücke zwischen den Strahlen
            for k in range(rays):
                if rng.random() > (.85 if ring < 60 else .33): continue
                p, q = R0[k][1], R0[(k + 1) % rays][1]
                def at(pts):
                    for z in pts:
                        if np.hypot(z[0] - c[0], z[1] - c[1]) > ring * S * rng.uniform(.85, 1.2): return z
                    return None
                u, v = at(p), at(q)
                if u and v:
                    mid = ((u[0] + v[0]) / 2 + rng.normal(0, 4 * S), (u[1] + v[1]) / 2 + rng.normal(0, 4 * S)); line([u, mid, v], 1.3, 1.0, 205)
                    if rng.random() < .5: fd.polygon([c, u, mid, v], fill=int(rng.uniform(14, 46)))
        for _ in range(26):   # zersplitterter Einschlag
            a = rng.uniform(0, 6.28); r = abs(rng.normal(0, 7)) * S; x, y = c[0] + np.cos(a) * r, c[1] + np.sin(a) * r; k = rng.uniform(1.5, 5) * S
            d.polygon([(x + rng.uniform(-k, k), y + rng.uniform(-k, k)) for _ in range(3)], fill=int(rng.uniform(120, 240)))
    f = np.asarray(fine.resize((N, N), Image.LANCZOS)).astype(float) / 255; g = np.asarray(facets.resize((N, N), Image.LANCZOS)).astype(float) / 255
    dark = np.roll(f, (2, 2), (0, 1)) * .55   # Schattenkante: die Tiefe des Risses
    halo = gaussian_filter(f, 3.0) * .22
    al = np.clip(f + g + halo, 0, 1); dk = np.clip(dark - f, 0, 1)
    A = np.clip(al * .8 + dk * .6, 0, .9); L = (al * .8 * 225 + dk * .6 * 22) / np.maximum(al * .8 + dk * .6, 1e-4)
    return Image.fromarray(np.dstack([L * .96, L, np.clip(L * 1.02, 0, 255), A * 255]).clip(0, 255).astype('uint8'), 'RGBA')

cracks([(.36, .58, 11, .42)]).save(G + 'glass_crack_1.png', optimize=True)
cracks([(.63, .36, 15, .62), (.28, .72, 10, .4)]).save(G + 'glass_crack_2.png', optimize=True)

# Brandzeichen: zwei Ringe, drei lange Striche hindurch, versengte Ränder
M = 1024; yy, xx = np.mgrid[0:M, 0:M]; u = (xx - 512) / 512.; v = (yy - 512) / 512.; n = lambda s, k: gaussian_filter(np.random.default_rng(k).normal(size=(M, M)), s) * s * 3.5
wob = n(55, 1) * .009 + n(9, 2) * .008; r = np.hypot(u, v) + wob
m = np.exp(-((r - .74) / .035) ** 2) + .55 * np.exp(-((r - .56) / .014) ** 2)
for k, (x0, l0) in enumerate([(-.24, .86), (0.0, .97), (.24, .88)]):
    x = u - x0 - v * .03 + n(30, 9 + k) * .012; m += np.exp(-(x / (.034 * (1 - .45 * np.abs(v)))) ** 2) * np.clip((l0 - np.abs(v + .02 + .03 * n(60, 30 + k))) / .16, 0, 1) ** .7
core = np.clip(m, 0, 1); soot = gaussian_filter(core, 16) * .75; sp = (n(1.6, 20) > 1.9) * np.clip(1 - np.abs(r - .6) * 1.9, 0, 1) * .55
a = np.clip(np.maximum(core * (.86 + .14 * np.clip(n(3, 21), -1, 1)), soot) + sp, 0, 1) * np.clip((1 - r) / .06, 0, 1)
ash = np.clip(n(5, 22) * .5, 0, 1) * core
col = np.dstack([20 + 70 * ash + 26 * (1 - core), 17 + 68 * ash + 14 * (1 - core), 16 + 70 * ash + 8 * (1 - core)])
Image.fromarray(np.dstack([col, a * 255]).clip(0, 255).astype('uint8'), 'RGBA').save(G + 'siege_mark.png', optimize=True)

# Bildchen: Fensterscheibe
w = Image.open(R + 'icons/items/cloth.png').size[0]; I = Image.new('RGBA', (w * 4, w * 4)); d = ImageDraw.Draw(I); q = w * 4
p = [(.22 * q, .2 * q), (.74 * q, .1 * q), (.8 * q, .8 * q), (.28 * q, .9 * q)]
d.polygon(p, fill=(150, 196, 205, 120)); d.line(p + [p[0]], fill=(214, 236, 240, 255), width=int(q * .018), joint='curve')
for t, a_ in ((.18, 120), (.3, 70), (.62, 90)):
    x = (.22 + .55 * t) * q; d.polygon([(x, .2 * q), (x + .06 * q, .19 * q), (x - .1 * q + .0 * q, .84 * q), (x - .14 * q, .85 * q)] if False else [(x + .1 * q, .17 * q), (x + .15 * q, .16 * q), (x + .02 * q, .86 * q), (x - .02 * q, .87 * q)], fill=(235, 250, 252, a_))
d.polygon([p[1], (p[1][0] + .022 * q, p[1][1] + .015 * q), (p[2][0] + .022 * q, p[2][1] + .012 * q), p[2]], fill=(90, 150, 140, 220))
I.resize((w, w), Image.LANCZOS).save(R + 'icons/items/window_pane.png', optimize=True)
bg = Image.new('RGB', (2560, 640), (70, 86, 80)); 
for k, f in enumerate(['glass_crack_1', 'glass_crack_2', 'siege_mark']):
    i = Image.open(G + f + '.png').resize((640, 640)); 
    if k == 2: bg.paste((190, 198, 205), (1280, 0, 1920, 640))
    bg.paste(i, (640 * k, 0), i)
ic = Image.open(R + 'icons/items/window_pane.png').resize((512, 512)); bg.paste(ic, (1984, 64), ic); bg.save('/tmp/tx/glass.png')
