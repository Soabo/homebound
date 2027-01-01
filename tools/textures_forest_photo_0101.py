"""Christians Fotos vom 01.01.2027 als nahtlose Texturen: Buchenlaub von oben (Lage 6 im Bodenstapel) und Buchenstamm mit Flechten (bark_beech).
Dazu Fichtenrinde mit Flechten (bark_spruce) und hängendes Moos (bark_moss). Aufruf: python3 … LAUBFOTO BUCHE FICHTE MOOS REPO-ORDNER"""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
leaf_f, bark_f, spruce_f, moss_f, repo = sys.argv[1:6]; G = repo + '/assets/textures/ground/'; N = 1024

def cut(a, b):
    """Bester Schnitt von oben nach unten durch zwei überlappende Streifen: Maske, wo b gilt (weich)"""
    e = ((gaussian_filter(a, (1, 1, 0)) - gaussian_filter(b, (1, 1, 0))) ** 2).sum(2); h, w = e.shape; c = e.copy()
    for y in range(1, h):
        p = np.pad(c[y - 1], 1, constant_values=1e18); c[y] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
    x = int(np.argmin(c[-1][8:-8])) + 8; m = np.zeros((h, w))
    for y in range(h - 1, -1, -1):
        m[y, x:] = 1
        if y: lo = max(x - 1, 4); x = lo + int(np.argmin(c[y - 1][lo:min(x + 2, w - 4)]))
    return gaussian_filter(m, 1.6)[..., None]

def wrap_x(im, o):
    """Rechter Überhang wird links eingeschnitten: danach passt rechts an links"""
    w = im.shape[1] - o; out = im[:, :w].copy(); m = cut(im[:, w:], im[:, :o]); out[:, :o] = im[:, w:] * (1 - m) + im[:, :o] * m; return out

def tileable(im, ox, oy): return wrap_x(wrap_x(im, ox).transpose(1, 0, 2), oy).transpose(1, 0, 2)

def even(im, s):
    low = np.dstack([gaussian_filter(im[..., k], s, mode='reflect') for k in range(3)]); return im / np.maximum(low, 1) * im.reshape(-1, 3).mean(0)

def normal(im, k, s=.9):
    l = im.mean(2) / 255.; h = gaussian_filter(l, s, mode='wrap') * .55 + gaussian_filter(l, 3, mode='wrap') * .9 - gaussian_filter(l, 22, mode='wrap') * 1.2
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.dstack([-gx, gy, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return Image.fromarray(((n * .5 + .5) * 255).astype('uint8'))

im = np.asarray(Image.open(leaf_f).convert('RGB')).astype(float)[820:2020, 120:1330]
im = even(im, 130); im = np.clip(im * np.array([1.16, .93, .60]), 0, 255)          # blaues Schattenlicht heraus
t = tileable(im, 170, 170); leaf = Image.fromarray(t.clip(0, 255).astype('uint8')).resize((N, N), Image.LANCZOS)
ln = normal(np.asarray(leaf).astype(float), 5.0)
for name, add in (('color', leaf), ('normal', ln)):
    f = G + f'ground_{name}_array.jpg'; old = Image.open(f).convert('RGB').crop((0, 0, N, 6 * N)); a = Image.new('RGB', (N, 7 * N)); a.paste(old, (0, 0)); a.paste(add, (0, 6 * N)); a.save(f, quality=93)
# Stamm: Zylinder abwickeln (Mitte 733, Halbmesser 308 Bildpunkte, ±62°)
src = np.asarray(Image.open(bark_f).convert('RGB')).astype(float); Y0, Y1 = 95, 1035; R = 308.; half = np.radians(62)
W = int(2 * half * R); ang = np.linspace(-half, half, W); xs = 733 + R * np.sin(ang); yy, xx = np.meshgrid(np.arange(Y0, Y1), xs, indexing='ij')
b = np.dstack([map_coordinates(src[..., k], [yy, xx], order=1) for k in range(3)])
b = even(b, 150); m = b.reshape(-1, 3).mean(0); b = np.clip((m + (b - m) * .58) * np.array([1.04, 1.0, .90]), 0, 255); b = tileable(b, 110, 130); print('Rinde', b.shape, 'Meter (Stamm 0,5 m):', b.shape[1] / 616 * .5, b.shape[0] / 616 * .5)
bark = Image.fromarray(b.clip(0, 255).astype('uint8')).resize((N, N), Image.LANCZOS); bark.save(G + 'bark_beech_color.jpg', quality=93)
normal(np.asarray(bark).astype(float), 3.2).save(G + 'bark_beech_normal.jpg', quality=93)
l = np.asarray(bark).astype(float).mean(2); Image.fromarray((205 + 30 * np.clip(l / 180, 0, 1)).astype('uint8')).convert('RGB').save(G + 'bark_beech_rough.jpg', quality=90)
# Fichte: der Stamm wird nach unten breiter, darum Mitte und Halbmesser je Zeile
src = np.asarray(Image.open(spruce_f).convert('RGB')).astype(float); Y = np.arange(150, 1350); k = (Y - 150) / 1200.
cx = 732 - 30 * k; rr = 408 + 44 * k; W = 900; ang = np.linspace(-np.radians(60), np.radians(60), W)
xx = cx[:, None] + rr[:, None] * np.sin(ang)[None]; yy = np.repeat(Y[:, None], W, 1).astype(float)
b = np.dstack([map_coordinates(src[..., c], [yy, xx], order=1) for c in range(3)]); b = even(b, 200); m = b.reshape(-1, 3).mean(0)
b = np.clip((m + (b - m) * .95) * np.array([1.10, 1.02, .90]), 0, 255); b = tileable(b, 150, 170)
sp = Image.fromarray(b.astype('uint8')).resize((N, N), Image.LANCZOS); sp.save(G + 'bark_spruce_color.jpg', quality=93); normal(np.asarray(sp).astype(float), 5.5).save(G + 'bark_spruce_normal.jpg', quality=93)
Image.new('RGB', (N, N), (232, 232, 232)).save(G + 'bark_spruce_rough.jpg', quality=90)
# Moos: dicht bewachsene Stelle unten am Stamm
mo = np.asarray(Image.open(moss_f).convert('RGB')).astype(float)[1560:2440, 400:1010]; mo = mo[:, :]; mo = even(mo, 90); mo = np.clip(mo * np.array([1.05, 1.0, .78]), 0, 255); mo = tileable(mo, 120, 170)
ms = Image.fromarray(mo.astype('uint8')).resize((512, 512), Image.LANCZOS); ms.save(G + 'bark_moss.jpg', quality=93)
o = Image.new('RGB', (1600, 800)); [o.paste(sp.resize((400, 400)), (400 * i, 400 * j)) for i in (0, 1) for j in (0, 1)]; [o.paste(ms.resize((400, 400)), (800 + 400 * i, 400 * j)) for i in (0, 1) for j in (0, 1)]; o.save('/tmp/tx/ph.png')
