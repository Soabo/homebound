# Hochaufgelöste Ersatzbilder für die alten 64-px-Pixeltexturen (Christian 23.12.2026: „grobe Texturen“).
# Pflanzenbilder (Gras, Farn, Laub, Nadeln, Maisblatt) werden mit cairo gezeichnet, der Rest entsteht aus den vorhandenen
# Fotos (CC0) und kachelbarem Rauschen. Die mittlere Farbe bleibt die der alten Bilder – alle Farbstiche im Spiel passen weiter.
# Aufruf: python3 -I tools/textures_gen2.py PROJEKT [name,name…]
# Ergebnis: assets/textures/gen/<art>.png (Pflanzen) bzw. <satz>_color|normal|rough.jpg
import sys, os, math
import numpy as np
import cv2
import cairocffi as cairo

PROJ = sys.argv[1]
ONLY = sys.argv[2].split(",") if len(sys.argv) > 2 else []
OUT = PROJ + "/assets/textures/gen/"
SRC = PROJ + "/assets/textures/ground/"
os.makedirs(OUT, exist_ok=True)
want = lambda n: not ONLY or n in ONLY


# --- Hilfen --------------------------------------------------------------------------------------
def surf(s):
    sf = cairo.ImageSurface(cairo.FORMAT_ARGB32, s, s)
    return sf, cairo.Context(sf)


def rgba(sf, s):
    a = np.frombuffer(sf.get_data(), np.uint8).reshape(s, s, 4).astype(np.float32) / 255   # BGRA, vormultipliziert
    al = a[..., 3:4]
    rgb = np.where(al > 0, a[..., :3] / np.maximum(al, 1e-4), 0)[..., ::-1]
    return rgb, al[..., 0]


def match(rgb, al, mean, spread=1.0, sat=1.0):
    for _ in range(3):                                      # Verstärkung je Farbkanal, Schatten bleiben neutral dunkel
        m = rgb[al > 0.5].mean(0); rgb = np.clip(rgb * (np.array(mean, np.float32) / 255 / m), 0, 1)
    m = rgb[al > 0.5].mean(0)
    g = (rgb @ np.array([.3, .59, .11], np.float32))[..., None]
    return np.clip((g + (rgb - g) * sat - m) * spread + m, 0, 1)


def bleed(rgb, al, back):
    """Farbe in die durchsichtigen Ränder ziehen (sonst dunkle Säume in den Verkleinerungen)."""
    w = al.copy(); c = rgb * al[..., None]
    for k in (5, 15, 41):
        bw = cv2.blur(al, (k, k), borderType=cv2.BORDER_REFLECT); bc = cv2.blur(rgb * al[..., None], (k, k), borderType=cv2.BORDER_REFLECT)
        t = (1 - np.minimum(w, 1))[..., None]
        c = c + t * bc / np.maximum(bw, 1e-3)[..., None] * (bw > 1e-3)[..., None]
        w = np.minimum(w + (bw > 1e-3), 1)
    return np.where(w[..., None] > 0, c, back)


def save_cut(name, rgb, al):
    b = bleed(rgb, al, rgb[al > 0.5].mean(0))
    im = np.dstack([b[..., ::-1], al])
    cv2.imwrite(OUT + name + ".png", (im * 255 + 0.5).clip(0, 255).astype(np.uint8))
    print(name, "Deckung %.2f" % (al > 0.5).mean(), "Mittel", (rgb[al > 0.5].mean(0) * 255).round())


def noise(s, octaves, base, persist=0.55, seed=0, stretch=(1, 1)):
    r = np.random.default_rng(seed); out = np.zeros((s, s), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        ny, nx = max(1, int(base * 2 ** o * stretch[0])), max(1, int(base * 2 ** o * stretch[1]))
        if ny > s or nx > s: break
        g = r.random((ny, nx), dtype=np.float32)
        big = cv2.copyMakeBorder(g, 3, 3, 3, 3, cv2.BORDER_WRAP)
        # auf Kachelgröße strecken, Rand umlaufend
        ys = (np.arange(s, dtype=np.float32) + 0.5) * ny / s - 0.5 + 3; xs = (np.arange(s, dtype=np.float32) + 0.5) * nx / s - 0.5 + 3
        mx, my = np.meshgrid(xs, ys)
        out += cv2.remap(big, mx, my, cv2.INTER_CUBIC) * amp; tot += amp; amp *= persist
    return out / tot


def save_pbr(name, col, height, k, rough):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * k; gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * k
    n = np.dstack([-gx, gy, np.ones_like(height)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    q = lambda a: (a * 255 + 0.5).clip(0, 255).astype(np.uint8)
    cv2.imwrite(OUT + name + "_color.jpg", q(col[..., ::-1]), [1, 91])
    cv2.imwrite(OUT + name + "_normal.jpg", q((n * 0.5 + 0.5)[..., ::-1]), [1, 92])
    cv2.imwrite(OUT + name + "_rough.jpg", q(rough), [1, 88])
    print(name, "Mittel", (col.mean((0, 1)) * 255).round())


def photo(f):
    return cv2.imread(f)[..., ::-1].astype(np.float32) / 255


# --- Pflanzen ----------------------------------------------------------------------------------------
def leaflet(c, x, y, ang, ln, wd, col, a=1.0):
    c.save(); c.translate(x, y); c.rotate(ang)
    c.move_to(0, 0); c.curve_to(ln * 0.3, -wd, ln * 0.75, -wd * 0.7, ln, 0); c.curve_to(ln * 0.75, wd * 0.7, ln * 0.3, wd, 0, 0)
    c.set_source_rgba(*col, a); c.fill(); c.restore()


def grass():
    s = 512; r = np.random.default_rng(14); sf, c = surf(s)
    blades = []
    for i in range(74):
        blades.append((r.uniform(0.15, 1.0) ** 0.8, r.uniform(26, s - 26)))
    blades.sort(key=lambda b: -b[0])                      # hohe Halme hinten
    for h, x in blades:
        H = h * (s - 14); lean = r.uniform(-0.42, 0.42) * H; w = r.uniform(3.2, 6.8) * (0.7 + 0.5 * h)
        # nahe am Bildrand nicht hinausragen
        lean = np.clip(x + lean, 10, s - 10) - x
        green = np.array([0.22, 0.37, 0.10]); dry = np.array([0.56, 0.47, 0.22]); t = r.random()
        col = green * r.uniform(0.7, 1.25) if t < 0.62 else dry * r.uniform(0.7, 1.1)
        droop = r.uniform(0.0, 0.16) * H
        tip = (x + lean, s - H + droop); mid = (x + lean * 0.22, s - H * 0.62)
        g = cairo.LinearGradient(0, s, 0, s - H)
        g.add_color_stop_rgba(0, *(col * 0.42), 1); g.add_color_stop_rgba(0.45, *(col * 0.95), 1); g.add_color_stop_rgba(1, *(col * 1.35 + 0.04), 1)
        c.move_to(x - w, s + 2); c.curve_to(x - w * 0.8, s - H * 0.35, mid[0] - w * 0.6, mid[1], *tip)
        c.curve_to(mid[0] + w * 0.6, mid[1], x + w * 0.8, s - H * 0.35, x + w, s + 2); c.close_path()
        c.set_source(g); c.fill()
        c.move_to(x, s); c.curve_to(x, s - H * 0.35, mid[0], mid[1], *tip)     # Mittelrippe
        c.set_source_rgba(*(col * 1.5), 0.45); c.set_line_width(1.1); c.stroke()
        if h > 0.75 and r.random() < 0.4:                                      # Rispe
            for k in range(16):
                q = k / 16; px = tip[0] + (mid[0] - tip[0]) * q * 0.28; py = tip[1] + (mid[1] - tip[1]) * q * 0.28
                leaflet(c, px, py, -math.pi / 2 + (1 if k % 2 else -1) * r.uniform(0.3, 0.8), r.uniform(7, 13), 2.0, dry * r.uniform(0.9, 1.3))
    rgb, al = rgba(sf, s); save_cut("grass_blades", match(rgb, al, (66, 77, 35), 1.0, .85), al)


def fern():
    s = 1024; r = np.random.default_rng(3); sf, c = surf(s)
    base = (s * 0.5, s * 0.985)
    fronds = [(-1.25, 0.60), (1.22, 0.62), (-0.92, 0.72), (0.95, 0.70), (-0.55, 0.84), (0.52, 0.86), (-0.2, 0.93), (0.16, 0.9), (0.0, 0.78)]
    for a, ln in fronds:
        L = ln * s * 0.98; n = 34; pts = []
        x, y = base; ang = a * 0.55; bend = a * 0.9 + r.uniform(-0.1, 0.1)
        for i in range(n + 1):
            t = i / n; th = ang + bend * t * t; pts.append((x, y, th)); x += math.sin(th) * L / n; y -= math.cos(th) * L / n
        shade = r.uniform(0.75, 1.15); brown = r.random() < 0.25
        base_c = np.array([0.36, 0.31, 0.19]) if brown else np.array([0.22, 0.34, 0.15])
        c.set_line_cap(1)
        for i in range(3, n):
            t = i / n; x, y, th = pts[i]
            ln2 = L * 0.21 * math.sin(math.pi * min(1, (t * 0.86 + 0.13))) ** 0.8 * (1 - t * 0.35)
            for sd in (-1, 1):
                pa = th - math.pi / 2 + sd * (1.18 - 0.35 * t) + r.uniform(-0.05, 0.05)
                col = base_c * shade * (0.62 + 0.75 * t) * r.uniform(0.88, 1.12)
                m = max(4, int(ln2 / 9))
                dx, dy = math.cos(pa), math.sin(pa)
                leaflet(c, x, y, pa, ln2, max(2.4, ln2 * 0.055), col * 0.85)
                for k in range(m):                                             # Fiederläppchen
                    q = (k + 0.6) / m; fl = ln2 * 0.17 * (1 - q * 0.72) + 2.5
                    for s2 in (-1, 1):
                        leaflet(c, x + dx * ln2 * q, y + dy * ln2 * q, pa + s2 * 1.02, fl, fl * 0.34, col * (1.0 + 0.2 * (s2 > 0)))
        c.move_to(*pts[0][:2])
        for p in pts[1:]: c.line_to(p[0], p[1])
        c.set_source_rgba(0.30, 0.24, 0.10, 1); c.set_line_width(5); c.stroke()
    rgb, al = rgba(sf, s); save_cut("fern", match(rgb, al, (50, 78, 31), 1.0, .85), al)


def beech(c, x, y, ang, ln, col):
    w = ln * 0.36
    c.save(); c.translate(x, y); c.rotate(ang)
    n = 7; c.move_to(0, 0)
    for sd in (-1, 1):
        rng = range(1, n + 1) if sd < 0 else range(n - 1, -1, -1)
        for i in rng:
            t = i / n; ww = w * math.sin(math.pi * t ** 0.85) ** 0.9 if 0 < t < 1 else 0
            c.line_to(t * ln - (0.02 * ln if sd > 0 else -0.0), sd * ww)
            if 0 < t < 1: c.line_to(t * ln + 0.035 * ln * -sd * -1, sd * ww * 0.93)
    c.close_path()
    g = cairo.LinearGradient(0, -w, 0, w)
    g.add_color_stop_rgba(0, *(col * 1.18), 1); g.add_color_stop_rgba(0.49, *(col * 1.05), 1); g.add_color_stop_rgba(0.51, *(col * 0.82), 1); g.add_color_stop_rgba(1, *(col * 0.9), 1)
    c.set_source(g); c.fill()
    c.set_line_width(max(1.0, ln * 0.018)); c.set_source_rgba(*(col * 1.45), 0.8); c.move_to(-ln * 0.12, 0); c.line_to(ln * 0.97, 0); c.stroke()
    c.set_line_width(max(0.6, ln * 0.009)); c.set_source_rgba(*(col * 0.62), 0.6)
    for i in range(1, 7):
        t = i / 7.5
        for sd in (-1, 1): c.move_to(t * ln, 0); c.line_to(min(t + 0.17, 0.97) * ln, sd * w * math.sin(math.pi * t) * 0.8)
    c.stroke(); c.restore()


def leaves():
    s = 1024; r = np.random.default_rng(15); sf, c = surf(s)
    # Zweige, dann Blätter von innen/dunkel nach außen/hell; Umriss unregelmäßig rund
    lobes = [(math.cos(a) * d, math.sin(a) * d, q) for a, d, q in [(0.3, .2, .27), (1.5, .22, .25), (2.7, .21, .26), (3.9, .22, .26), (5.1, .2, .27), (0, 0, .26)]]
    c.set_line_cap(1)
    for i in range(11):
        a = i / 11 * math.tau + r.uniform(-.2, .2); L = s * r.uniform(.3, .42)
        c.move_to(s / 2, s / 2); c.curve_to(s / 2 + math.cos(a + .3) * L * .4, s / 2 + math.sin(a + .3) * L * .4, s / 2 + math.cos(a) * L * .7, s / 2 + math.sin(a) * L * .7, s / 2 + math.cos(a) * L, s / 2 + math.sin(a) * L)
        c.set_source_rgba(.36, .30, .2, 1); c.set_line_width(r.uniform(4, 8)); c.stroke()
    N = 330
    for i in range(N):
        t = i / N; lx, ly, q = lobes[r.integers(0, len(lobes))]
        a = r.uniform(0, math.tau); d = q * math.sqrt(r.random())
        x = s * (.5 + lx + math.cos(a) * d * .92); y = s * (.5 + ly + math.sin(a) * d * .92)
        out = math.atan2(y - s / 2, x - s / 2) + r.uniform(-1.0, 1.0)
        base = np.array([.52, .66, .30]) if r.random() < .75 else np.array([.70, .72, .34])
        beech(c, x, y, out, r.uniform(52, 82), base * (0.62 + 0.62 * t) * r.uniform(.88, 1.12))
    rgb, al = rgba(sf, s); save_cut("leaves", match(rgb, al, (160, 176, 104), 1.0, .8), al)


def needles():
    """Kachelbares dichtes Nadelwerk: viele Zweiglein mit Nadeln, von dunkel (hinten) nach hell (vorn)."""
    s = 1024; r = np.random.default_rng(13); sf, c = surf(s)
    c.set_source_rgb(.13, .16, .13); c.paint(); c.set_line_cap(1)
    N = 760
    for i in range(N):
        t = i / N; x, y = r.uniform(0, s, 2); a = r.choice([0.6, 2.5, 3.7, 5.6]) + r.normal(0, .35); L = r.uniform(110, 190)
        b = (0.30 + 0.82 * t) * r.uniform(.88, 1.12); col = np.array([.58, .66, .56]) * b
        for ox in (-s, 0, s):
            for oy in (-s, 0, s):
                X, Y = x + ox, y + oy
                if X < -220 or X > s + 220 or Y < -220 or Y > s + 220: continue
                c.save(); c.translate(X, Y); c.rotate(a)
                c.set_source_rgb(*(np.array([.46, .38, .28]) * b)); c.set_line_width(3.6); c.move_to(0, 0); c.line_to(L, 0); c.stroke()
                rr = np.random.default_rng(1000 + i); k = int(L / 3.6)
                for half in (0, 1):                       # zwei Helligkeiten: Unter- und Oberseite
                    c.set_source_rgb(*np.clip(col * (0.8 if half == 0 else 1.22), 0, 1)); c.set_line_width(2.5)
                    for j in range(half, k, 2):
                        q = j * 3.6; sd = 1 if (j // 2) % 2 else -1; n = rr.uniform(20, 30) * (1 - .45 * (q / L) ** 3); an = sd * rr.uniform(.72, 1.1)
                        c.move_to(q, 0); c.line_to(q + math.cos(an) * n, math.sin(an) * n)
                    c.stroke()
                c.restore()
    rgb, al = rgba(sf, s); rgb = match(rgb, al, (163, 173, 159), 0.95)
    cv2.imwrite(OUT + "needles.png", (rgb[..., ::-1] * 255).clip(0, 255).astype(np.uint8)); print("needles")


def blueberry():
    """Heidelbeerstrauch im Spätherbst: feine, kantige grüne Triebe, kleine Blätter grün bis rostrot, viele schon kahl."""
    s = 1024; r = np.random.default_rng(41); sf, c = surf(s); c.set_line_cap(1); jobs = []
    def shoot(x, y, a, L, w, d):
        n = max(5, int(L / 16)); bend = r.uniform(-.35, .35); pts = [(x, y)]
        for i in range(n):
            a2 = a + bend * i / n + r.uniform(-.14, .14); x += math.sin(a2) * L / n; y -= math.cos(a2) * L / n
            if ((x - s * .5) / (s * .465)) ** 2 + ((s - y) / (s * .95)) ** 2 > 1: break   # Kuppel: nichts an der Bildkante abschneiden
            pts.append((x, y))
            if d < 3 and i > 1 and r.random() < (.34, .27, .12)[d]:
                shoot(x, y, a2 + r.choice([-1, 1]) * r.uniform(.4, .95), L * r.uniform(.38, .62) * (1 - .4 * i / n), w * .62, d + 1)
        jobs.append((d, pts, w, r.random()))
    for k in range(17):
        q = (k + .5) / 17 * 2 - 1; shoot(s * .5 + q * s * .30, s + 4, q * .75 + r.uniform(-.15, .15), s * r.uniform(.55, .92) * (1 - .35 * abs(q)), 8.0, 0)
    jobs.sort(key=lambda j: (j[3] > .5, j[0]))
    for d, pts, w, q in jobs:
        if len(pts) < 3: continue
        shade = .55 + .6 * q; col = (np.array([.30, .34, .13]) if d else np.array([.31, .24, .14])) * shade
        c.set_source_rgb(*col); c.set_line_width(max(w, 2.6)); c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; c.stroke()
        if d == 0: continue
        for i in range(1, len(pts)):
            if r.random() < .42: continue
            x, y = pts[i]; an = math.atan2(pts[i][1] - pts[i - 1][1], pts[i][0] - pts[i - 1][0]) + r.choice([-1, 1]) * r.uniform(.5, 1.2)
            t = r.random(); lc = np.array([.24, .36, .13]) if t < .52 else (np.array([.50, .22, .10]) if t < .82 else np.array([.55, .40, .14]))
            leaflet(c, x, y, an, r.uniform(20, 34), r.uniform(6, 9.5), lc * shade * r.uniform(.8, 1.25))
    rgb, al = rgba(sf, s); save_cut("blueberry", match(rgb, al, (66, 62, 33), 1.05, .85), al)


def snow_pad():
    """Schneepolster auf einem Ast von oben (links Stamm, rechts Spitze): knollig, mit Lücken; Helligkeit = weiches Licht."""
    s = 512; h = 256; r = np.random.default_rng(8); f = np.zeros((h, s), np.float32); yy, xx = np.mgrid[0:h, 0:s].astype(np.float32)
    for i in range(150):
        t = r.random(); x = 26 + t * (s - 60); env = (.30 + .70 * math.sin(math.pi * min(1, .15 + .8 * t))) * h * .36
        y = h / 2 + r.normal(0, .5) * env; rad = r.uniform(13, 30) * (1 - .35 * t); y = np.clip(y, rad + 8, h - rad - 8)
        d = 1 - ((xx - x) ** 2 / (rad * 1.35) ** 2 + (yy - y) ** 2 / rad ** 2); f = np.maximum(f, np.sqrt(np.clip(d, 0, 1)) * (rad / 30) ** .5)
    n = noise(512, 5, 6, .6, 4)[:h]; f = cv2.GaussianBlur(f.astype(np.float32), (0, 0), 2.2); al = np.clip((f - .30 - (n - .5) * .55) * 7, 0, 1)
    gx = cv2.Sobel(f, cv2.CV_32F, 1, 0, ksize=5); gy = cv2.Sobel(f, cv2.CV_32F, 0, 1, ksize=5)
    lum = np.clip(.80 + .20 * f - .006 * gx * 4 - .008 * gy * 4 + (n - .5) * .10, .55, 1)
    rgb = np.dstack([lum * .965, lum * .985, lum]); b = bleed(rgb, al, np.array([.85, .88, .92]))
    cv2.imwrite(OUT + "snow_pad.png", (np.dstack([b[..., ::-1], al]) * 255 + .5).clip(0, 255).astype(np.uint8)); print("snow_pad", al.mean())


def fir_branch():
    """Fichtenast von oben: links der Stamm, rechts die Spitze (obere drei Viertel); darunter deckendes Nadelwerk für den Kern."""
    s = 1024; r = np.random.default_rng(17); sf, c = surf(s); c.set_line_cap(1); H = s * .75
    dens = np.asarray(cv2.imread(OUT + "needles.png")[..., ::-1], np.float32) / 255
    def twig(x, y, a, L, b, seed):
        rr = np.random.default_rng(seed); bend = rr.uniform(-.25, .25); n = max(6, int(L / 4.2)); pts = []
        for i in range(n + 1):
            t = i / n; pts.append((x, y, a + bend * t)); x += math.cos(a + bend * t) * L / n; y += math.sin(a + bend * t) * L / n
        for half, m in ((0, .62), (1, .95), (2, 1.28)):
            c.set_source_rgb(*np.clip(np.array([.60, .68, .57]) * b * m, 0, 1)); c.set_line_width(3.1 if half < 2 else 2.3)
            for i in range(half, n + 1, 1 if half < 2 else 2):
                t = i / n; px, py, th = pts[i]; ln = rr.uniform(15, 22) * (1 - .35 * t)
                for sd in (-1, 1):
                    an = th + sd * rr.uniform(.62, 1.05) * (1 - .5 * t ** 4); c.move_to(px, py); c.line_to(px + math.cos(an) * ln, py + math.sin(an) * ln)
            c.stroke()
        c.set_source_rgb(*(np.array([.50, .40, .30]) * b)); c.set_line_width(3.2); c.move_to(*pts[0][:2]); [c.line_to(*q[:2]) for q in pts[1:]]; c.stroke()
    y0 = H / 2; jobs = []
    for i in range(17):
        t = i / 17; x = s * (.0 + t * .93); y = y0 + math.sin(t * 5) * 8
        L = H * .56 * (math.sin(math.pi * min(1, .16 + t * .80)) ** .8) * r.uniform(.8, 1.05)
        for sd in (-1, 1):
            a = sd * (1.02 - .42 * t + r.uniform(-.1, .1)); jobs.append((x + r.uniform(-8, 8), y, a, max(L, 46), 1))
            for k in range(int(L / 78)):
                q = (k + .7) / max(1, int(L / 78)); 
                for s2 in (-1, 1): jobs.append((x + math.cos(a) * L * q, y + math.sin(a) * L * q, a + s2 * .72, L * .34 * (1 - q * .55) + 22, 0))
    r.shuffle(jobs); jobs = [j for j in jobs if j[4] == 0] + [j for j in jobs if j[4] == 1]
    for i, (x, y, a, L, k) in enumerate(jobs):
        if y < 12 or y > H - 12: continue
        lim = (H - 8 - y) if a > 0 else (y - 8); L = min(L, lim / max(.2, abs(math.sin(a))))
        twig(x, y, a, L, (.55 + .5 * i / len(jobs)) * r.uniform(.88, 1.12), 500 + i)
    twig(0, y0, 0, s * .97, 1.1, 9)
    rgb, al = rgba(sf, s); al[int(H) - 4:] = 0; rgb = match(rgb, al, (163, 173, 159))
    z = int(s * .78); rgb[z:] = dens[z:]; al[z:] = 1
    save_cut("fir_branch", rgb, al)


def frost_pane():
    """Eisblumen für die Fensterscheiben: wachsen von den Rändern nach innen. Alpha = Dicke des Reifs."""
    s = 1024; r = np.random.default_rng(120); sf, c = surf(s); c.set_line_cap(1)
    def plume(x, y, a, L, w, depth):
        n = max(6, int(L / 9)); bend = r.uniform(-1.5, 1.5); pts = []
        for i in range(n + 1):
            t = i / n; pts.append((x, y, a + bend * t * t)); x += math.cos(a + bend * t * t) * L / n; y += math.sin(a + bend * t * t) * L / n
        for i in range(n):
            c.set_line_width(max(.7, w * (1 - i / n))); c.move_to(*pts[i][:2]); c.line_to(*pts[i + 1][:2]); c.set_source_rgba(1, 1, 1, .8 - .3 * i / n); c.stroke()
            if depth > 0 and i > 0:
                q = math.sin(math.pi * min(1, i / n * .9 + .1)) ** .7
                for sd in (-1, 1): plume(pts[i][0], pts[i][1], pts[i][2] + sd * r.uniform(.75, 1.05), L * .30 * q + 6, w * .5, depth - 1)
    for k in range(44):
        e = r.integers(0, 4); u = r.uniform(-20, s + 20)
        x, y, a = [(u, s + 6, -math.pi / 2), (u, -6, math.pi / 2), (-6, u, 0), (s + 6, u, math.pi)][e if r.random() > .35 else 0]
        plume(x, y, a + r.uniform(-.7, .7), r.uniform(130, 400) * (1.15 if e == 0 else .8), 4.2, 2)
    _, al = rgba(sf, s)
    yy, xx = np.mgrid[0:s, 0:s] / s; edge = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy + .06, (1 - yy) * .8)); f = noise(s, 6, 6, .6, 121)
    haze = np.clip(1 - edge / np.maximum(.17 + (f - .5) * .5, .05), 0, 1) ** 1.6 * (.45 + .3 * noise(s, 3, 90, .7, 122)); al = np.clip(np.maximum(al * .95, haze) + haze * .3, 0, 1).astype(np.float32)
    col = np.ones((s, s, 3), np.float32) * np.array([.90, .95, 1.0], np.float32)
    cv2.imwrite(OUT + "frost_pane.png", (np.dstack([col[..., ::-1], al]) * 255).astype(np.uint8)); print("frost_pane Deckung %.2f" % al.mean())


def leaf_single():
    s = 128; sf, c = surf(s); beech(c, 14, 64, 0, 104, np.array([.62, .40, .18])); rgb, al = rgba(sf, s); save_cut("leaf_single", rgb, al)


def corn_leaf():
    s = 512; r = np.random.default_rng(5); sf, c = surf(s)
    # Umriss: unten breit, oben spitz, Rand leicht wellig und eingerissen
    L, R = [], []
    for i in range(65):
        t = i / 64; y = s - t * (s - 8); w = s * .46 * (1 - max(0, (t - .6) / .4) ** 1.7) * (0.97 + .03 * math.sin(t * 21))
        L.append((s / 2 - w + r.uniform(0, 5), y)); R.append((s / 2 + w - r.uniform(0, 5), y))
    c.move_to(*L[0]); [c.line_to(*p) for p in L[1:]]; [c.line_to(*p) for p in R[::-1]]; c.close_path()
    c.set_source_rgb(.86, .87, .75); c.fill_preserve(); c.clip()
    for i in range(70):
        x = i / 70 * s + r.uniform(-1, 1); c.move_to(x, s); c.line_to(s / 2 + (x - s / 2) * .55, 0)
        v = r.uniform(.72, 1.02); c.set_source_rgba(v, v, v * .86, .55); c.set_line_width(r.uniform(1, 3)); c.stroke()
    c.move_to(s / 2, s); c.line_to(s / 2, 0); c.set_source_rgba(.97, .96, .86, 1); c.set_line_width(13); c.stroke()
    c.move_to(s / 2 - 8, s); c.line_to(s / 2 - 3, 0); c.set_source_rgba(.6, .6, .46, .8); c.set_line_width(2); c.stroke()
    for i in range(46):                                    # Welkflecken, Rand vertrocknet
        x, y = r.uniform(0, s, 2); q = r.uniform(3, 15)
        g = cairo.RadialGradient(x, y, 0, x, y, q); g.add_color_stop_rgba(0, .66, .5, .3, .8); g.add_color_stop_rgba(1, .7, .55, .32, 0); c.set_source(g); c.paint()
    c.move_to(*L[0]); [c.line_to(*p) for p in L[1:]]; [c.line_to(*p) for p in R[::-1]]
    c.set_source_rgba(.74, .58, .36, .85); c.set_line_width(13); c.stroke()
    rgb, al = rgba(sf, s); save_cut("corn_leaf", match(rgb, al, (218, 221, 195)), al)


def water():
    """Ruhige, kachelbare Wellen statt der Pixel-Schlangen (der Shader macht daraus die Bewegung)."""
    s = 512; a = noise(s, 5, 6, .5, 21, (1.6, .8)); b = noise(s, 5, 7, .5, 22, (1.6, .8))
    ridge = lambda n: 1 - np.abs(n - n.mean()) * 5
    w = np.clip(ridge(a) * .6 + ridge(b) * .4, 0, 1) ** 2
    col = np.array([54, 72, 70], np.float32) / 255 + (np.dstack([w * .9 + a * .3, w + b * .3, w * .95 + a * .15]) - np.array([.6, .65, .55])) * .16
    m = col.mean((0, 1)); col += np.array([54, 72, 70]) / 255 - m
    cv2.imwrite(OUT + "water.png", (col[..., ::-1] * 255).clip(0, 255).astype(np.uint8)); print("water")


# --- Oberflächen (Farbe, Relief, Rauheit) ----------------------------------------------------------------
S = 1024
lum = lambda a: a @ np.array([.3, .59, .11], np.float32)


def scratches(count, seed, lmin, lmax, lw):
    r = np.random.default_rng(seed); m = np.zeros((S, S), np.uint8)
    for i in range(count):
        x, y = r.uniform(0, S, 2); a = r.uniform(0, math.tau); L = r.uniform(lmin, lmax); b = r.uniform(-.25, .25)
        p = [(x + math.cos(a + b * t) * L * t, y + math.sin(a + b * t) * L * t) for t in np.linspace(0, 1, 8)]
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                cv2.polylines(m, [((np.array(p) + (ox, oy)) * 16).astype(np.int32)], False, int(r.integers(60, 255)), lw, cv2.LINE_AA, 4)
    return m.astype(np.float32) / 255


def metal():
    """Altes Blech: matter Zinkgrund, feine Kratzer, Fingerflecken, Rostnarben – neutral grau, damit jeder Farbstich passt."""
    a = noise(S, 7, 3, .55, 31); f = noise(S, 3, 170, .6, 32); sp = noise(S, 5, 9, .55, 33, (1, 1))
    sc = scratches(420, 34, 30, 260, 1); fl = np.clip((sp - .62) * 6, 0, 1)      # Rostflecken
    v = .60 + (a - .5) * .34 + (f - .5) * .12 + sc * .13 - np.clip(.42 - a, 0, 1) * .5
    col = np.dstack([v * 1.01, v * .995, v * .985])
    pit = np.clip((noise(S, 3, 60, .6, 35) - .60) * 9, 0, 1) * np.clip((sp - .49) * 5, 0, 1); t = np.clip(fl * .55 + pit * .8, 0, .9)[..., None]
    col = col * (1 - t) + np.array([.42, .27, .17], np.float32) * (.6 + f[..., None] * .7) * t
    save_pbr("metal", col, a * .5 + f * .25 - sc * .25 - pit * .5, 2.2, np.clip(.62 + (a - .5) * .5 + t[..., 0] * .35 - sc * .15, .3, 1))


def fab_plain():
    """Neutraler Leinenstoff aus dem Foto der Bettwäsche – für alles Eingefärbte (Jacken, Säcke, Kartons, Decken)."""
    g = lum(photo(SRC + "fab_bed_color.jpg")); g = g / g.mean(); w = noise(S, 5, 4, .5, 41)
    v = np.clip(.52 * (1 + (g - 1) * 1.5) * (.86 + w * .28), 0, 1)
    save_pbr("fab_plain", np.dstack([v, v, v * .97]), g * .5, 5.0, np.full((S, S), .93, np.float32))


def cardboard():
    """Karton: glatte Pappe mit Fasern, durchscheinenden Wellen und Knicken."""
    x = np.arange(S, dtype=np.float32)[None, :].repeat(S, 0); wave = np.sin(x * math.tau * 44 / S)
    f = noise(S, 2, 110, .6, 43, (.25, 2.2)); a = noise(S, 6, 3, .55, 44); sp = np.clip((noise(S, 2, 240, .5, 45) - .72) * 6, 0, 1)
    v = .60 + wave * .012 + (f - .5) * .10 + (a - .5) * .16 - sp * .10
    save_pbr("cardboard", np.dstack([v * 1.10, v * .93, v * .70]), wave * .05 + f * .18 + a * .2, 3.0, np.clip(.86 + (f - .5) * .1, 0, 1))


def fab_plaid():
    """Karierte Wolldecke, rot-blau wie die alte Pixeldecke, aber gewebt."""
    g = lum(photo(SRC + "fab_blanket_color.jpg")); g = g / g.mean(); u = np.arange(S) / S * 4 % 1.0
    def band(p): return np.where(p < .5, 0., 1.) * 1.0
    red, blue, line = np.array([.33, .11, .10]), np.array([.17, .19, .27]), np.array([.55, .49, .38])
    U = np.stack([red if t < .5 else blue for t in u]); L = np.array([(.23 < t < .27) or (.73 < t < .77) for t in u], np.float32)[:, None]
    row = U * (1 - L * .8) + line * L * .8
    twill = ((np.arange(S)[:, None] + np.arange(S)[None, :]) // 3 % 2).astype(np.float32); twill = cv2.GaussianBlur(twill, (0, 0), .9)[..., None]
    col = (row[None, :, :] * twill + row[:, None, :] * (1 - twill)) * (1 + (g[..., None] - 1) * 2.5) * (.8 + noise(S, 5, 5, .5, 47)[..., None] * .4)
    save_pbr("fab_plaid", col.astype(np.float32), twill[..., 0] * .3 + g * .3, 4.0, np.full((S, S), .96, np.float32))


def moss():
    """Moospolster aus der Waldboden-Aufnahme, grün gezogen."""
    a = cv2.imread(SRC + "ground_color_array.jpg")[:S, :, ::-1].astype(np.float32) / 255
    g = lum(a); g = g / g.mean(); h = noise(S, 5, 7, .55, 51); f = noise(S, 3, 120, .7, 52)
    v = np.clip((g * .55 + f * .7 + .1) * (.55 + h * .9), 0, 2)[..., None]
    col = v * np.array([.25, .345, .125]) * (1 + (h[..., None] - .5) * np.array([.5, .1, .1]))
    save_pbr("moss", col.astype(np.float32), h * 2.2 + f * .7 + g * .15, 4.0, np.full((S, S), .97, np.float32))


def soil():
    """Erde: krümelig, hell-neutral (die Farbe kommt immer vom Farbstich)."""
    a = cv2.imread(SRC + "ground_color_array.jpg")[S:2 * S, :, ::-1].astype(np.float32) / 255
    g = lum(a); g = g / g.mean(); h = noise(S, 6, 12, .62, 55)
    v = np.clip(.62 * (1 + (g - 1) * .9) * (.7 + h * .6), 0, 1)
    save_pbr("soil", np.dstack([v, v * .99, v * .96]), g * .5 + h * 1.2, 4.0, np.full((S, S), .95, np.float32))


def stones(name, n, seed, mean, grout, joint, bright):
    """Bruchsteinmauer: versetzte, abgerundete Steine mit echter Felsstruktur und zurückliegendem Mörtel."""
    r = np.random.default_rng(seed); rock = photo(SRC + "rock_color.jpg"); rh = lum(rock)
    rows = n; pts = []
    for i in range(rows):
        k = n - 2 + int(r.integers(0, 3)); off = r.random()
        for j in range(k): pts.append(((j + off + r.uniform(-.2, .2)) / k * S % S, (i + .5 + r.uniform(-.17, .17)) / rows * S))
    P = np.array(pts, np.float32); yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    wob = 26; xw = xx + (noise(S, 4, 8, .5, seed + 1) - .5) * wob * 2; yw = yy + (noise(S, 4, 8, .5, seed + 2) - .5) * wob * 2
    d1 = np.full((S, S), 1e9, np.float32); d2 = d1.copy(); idx = np.zeros((S, S), np.int32)
    for i, (px, py) in enumerate(P):
        dx = np.abs(xw - px) % S; dx = np.minimum(dx, S - dx); dy = np.abs(yw - py) % S; dy = np.minimum(dy, S - dy)
        d = np.sqrt((dx * .8) ** 2 + (dy * 1.12) ** 2)
        near = d < d1; d2 = np.where(near, d1, np.minimum(d2, d)); idx = np.where(near, i, idx); d1 = np.where(near, d, d1)
    edge = d2 - d1; t = np.clip((edge - joint) / (joint * 1.3), 0, 1); t = t * t * (3 - 2 * t); dome = np.clip(edge / (S / n * .5), 0, 1) ** .45
    shift = r.integers(0, S, (len(P), 2)); tone = r.uniform(.72, 1.28, len(P)); hue = r.normal(0, .014, (len(P), 3))
    sy = (yy.astype(int) + shift[idx, 0]) % S; sx = (xx.astype(int) + shift[idx, 1]) % S
    st = rock[sy, sx] * tone[idx][..., None] * (1 + hue[idx]) * bright; f = noise(S, 5, 24, .65, seed + 3)
    mo = np.array(grout) * (.7 + f[..., None] * .6)
    col = st * t[..., None] * (.62 + .38 * dome[..., None]) + mo * (1 - t[..., None]) * (.55 + .45 * np.clip(edge / joint, 0, 1))[..., None]
    m = np.array(mean) / 255; col *= m / col.mean((0, 1))
    # Moos und Feuchte in den Fugen
    g = np.clip((noise(S, 5, 5, .6, seed + 4) - .55) * 5, 0, 1) * (1 - t * .75); col = col * (1 - g[..., None] * .55) + np.array([.16, .2, .08]) * g[..., None] * .55
    save_pbr(name, col.astype(np.float32), (dome * 7 * t + rh[sy, sx] * 1.6 * t + f * .8), 3.2, np.clip(.86 + (1 - t) * .1, 0, 1))


def log_end():
    """Stirnholz: Jahresringe, Trockenrisse, Sägespuren, Rindenrand. Farbmitte wie bisher."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); X, Y = (xx - S * .5) / (S * .5), (yy - S * .5) / (S * .5)
    a = np.arctan2(Y, X); wob = (noise(S, 4, 3, .5, 61) - .5); rad = np.sqrt((X + .03) ** 2 + (Y * 1.03 - .02) ** 2) * (1 + wob * .10)
    ringw = noise(S, 2, 4, .5, 62); ph = rad * 27 + ringw * 1.6; saw = ph % 1.0; ring = np.clip(saw ** 3 * 1.0, 0, 1)      # Frühholz hell → Spätholz dunkel, harte Kante
    f = noise(S, 3, 150, .6, 63); kerf = (np.sin((xx * .33 + yy * .94) * .35 + wob * 9) * .5 + .5)
    crack = np.zeros((S, S), np.float32); r = np.random.default_rng(64)
    for k in range(9):
        a0 = r.uniform(-math.pi, math.pi); ln = r.uniform(.45, .95) if k < 3 else r.uniform(.15, .4); r0 = 0 if k < 3 else r.uniform(.5, .7)
        da = np.abs(np.angle(np.exp(1j * (a - a0 - (wob * .5))))) * rad; w = np.clip(1 - np.abs(rad - r0) / ln, 0, 1) * .011
        crack = np.maximum(crack, np.clip(1 - da / np.maximum(w, 1e-4), 0, 1) * (rad > r0))
    wood = np.array([.80, .60, .38]); late = np.array([.50, .31, .17]); heart = np.clip(1 - rad / .5, 0, 1)[..., None]
    col = wood * (1 - ring[..., None] * .75) + late * ring[..., None] * .75; col = col * (1 - heart * .16)
    col *= (.86 + f[..., None] * .22) * (.98 + kerf[..., None] * .03); col *= 1 - crack[..., None] * .8
    bark = np.clip((rad - .885) / .02, 0, 1)[..., None]; bk = np.array([.21, .15, .11]) * (.6 + f[..., None] * .8); col = col * (1 - bark) + bk * bark
    save_pbr("log_end", col.astype(np.float32), -ring * .5 - crack * 4 + kerf * .08 + bark[..., 0] * f * 5, 2.0, np.full((S, S), .88, np.float32))


def alien_skin():
    """Fremde Haut: feuchte Zellen, darunter verzweigte Adern."""
    r = np.random.default_rng(71); yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); a = noise(S, 6, 4, .55, 72)
    xw = xx + (noise(S, 4, 6, .5, 73) - .5) * 70; yw = yy + (noise(S, 4, 6, .5, 74) - .5) * 70
    d1 = np.full((S, S), 1e9, np.float32); d2 = d1.copy()
    for px, py in r.uniform(0, S, (230, 2)):
        dx = np.abs(xw - px) % S; dx = np.minimum(dx, S - dx); dy = np.abs(yw - py) % S; dy = np.minimum(dy, S - dy); d = np.hypot(dx, dy)
        near = d < d1; d2 = np.where(near, d1, np.minimum(d2, d)); d1 = np.where(near, d, d1)
    cell = np.clip((d2 - d1) / 26, 0, 1) ** .6
    v1 = np.abs(noise(S, 5, 4, .5, 75) - .5); vein = np.clip(1 - v1 / .018, 0, 1); vein = cv2.GaussianBlur(vein, (0, 0), 1.6, borderType=cv2.BORDER_WRAP if False else cv2.BORDER_REFLECT)
    v2 = np.abs(noise(S, 5, 9, .5, 76) - .5); fine = np.clip(1 - v2 / .012, 0, 1)
    b = .40 + cell * .17 + (a - .5) * .28; col = np.dstack([b * 1.0, b * 1.05, b * .97])
    col = col * (1 - vein[..., None] * .55) + np.array([.22, .20, .33]) * vein[..., None] * .55; col = col * (1 - fine[..., None] * .22)
    save_pbr("alien_skin", col.astype(np.float32), cell * 5 + vein * 3 + a * 2, 2.6, np.clip(.62 - cell * .28 + a * .15, .15, 1))


def oak(name, src, sat, gain, mix):
    """Möbelholz: Foto entsättigt und Kontrast gemildert (das Original leuchtet orange)."""
    a = photo(SRC + src + "_color.jpg"); g = lum(a)[..., None]; m = a.mean((0, 1)); b = m + (a - m) * mix
    b = lum(b)[..., None] + (b - lum(b)[..., None]) * sat; b = np.clip(b * np.array(gain), 0, 1)
    cv2.imwrite(OUT + name + "_color.jpg", (b[..., ::-1] * 255).clip(0, 255).astype(np.uint8), [1, 91])
    for k in ("normal", "rough"): cv2.imwrite(OUT + name + f"_{k}.jpg", cv2.imread(SRC + f"{src}_{k}.jpg"), [1, 91])
    print(name, "Mittel", (b.mean((0, 1)) * 255).round())


def plaster():
    """Kalkputz mit Kellenspuren, Haarrissen, Laufspuren und Feuchteflecken (der alte war fast eine weiße Fläche)."""
    a = noise(S, 7, 3, .58, 91); b = noise(S, 4, 26, .6, 92); f = noise(S, 2, 200, .6, 93); tr = noise(S, 5, 7, .6, 94, (.7, 1.7)); st = noise(S, 5, 2, .6, 95, (.35, 5))
    cr = np.clip(1 - np.abs(noise(S, 6, 5, .52, 96) - .5) / .0022, 0, 1) * (noise(S, 3, 3, .5, 97) > .54)
    v = .83 * (.90 + (a - .5) * .34 + (b - .5) * .14 + (tr - .5) * .20 + (f - .5) * .07) + .083 - np.clip(st - .58, 0, 1) * .32
    col = np.dstack([v * 1.03, v * .995, v * .92]); w = np.clip((a - .60) * 4, 0, 1)[..., None]
    col = col * (1 - w * .30) + np.array([.60, .55, .42]) * w * .30; col *= 1 - cr[..., None] * .35
    save_pbr("plaster", col.astype(np.float32), tr * 3.0 + b * 1.4 + f * .5 - cr * 1.2, 4.0, np.full((S, S), .93, np.float32))


def grime():
    """Fast weißes Schmutz- und Abriebbild für alles einfarbig Gestrichene: nimmt den Flächen das Glatte."""
    a = noise(S, 7, 4, .58, 101); f = noise(S, 3, 130, .6, 102); sc = scratches(150, 103, 40, 220, 1); d = np.clip((noise(S, 6, 3, .62, 104) - .60) * 3, 0, 1)
    v = np.clip(.97 + (a - .5) * .20 + (f - .5) * .10 - d * .11 + sc * .05, 0, 1)
    c = np.dstack([v, v - d * .012, v - d * .03]); cv2.imwrite(OUT + "grime.jpg", (c[..., ::-1] * 255).clip(0, 255).astype(np.uint8), [1, 90]); print("grime Mittel", v.mean())


def rug():
    c = cv2.imread(PROJ + "/assets/textures/house/rug_fleckerl_color.jpg"); n = cv2.imread(PROJ + "/assets/textures/house/rug_fleckerl_normal.jpg")
    cv2.imwrite(OUT + "rug_color.jpg", c, [1, 90]); cv2.imwrite(OUT + "rug_normal.jpg", n, [1, 90]); cv2.imwrite(OUT + "rug_rough.jpg", np.full((64, 64), 245, np.uint8))
    print("rug Mittel", c[..., ::-1].mean((0, 1)).round())


JOBS = [("plaster", plaster), ("grime", grime), ("rug", rug), ("metal", metal), ("fab_plain", fab_plain), ("cardboard", cardboard), ("fab_plaid", fab_plaid), ("moss", moss), ("soil", soil),
        ("masonry", lambda: stones("masonry", 7, 81, (112, 108, 101), (.34, .32, .28), 7, 1.0)), ("log_end", log_end), ("alien_skin", alien_skin),
        ("oak", lambda: oak("oak", "furn_cabinet", .50, (.92, .92, .95), .62)), ("oak_top", lambda: oak("oak_top", "furn_table", .55, (.95, .95, .97), .85))]
for n, f in JOBS:
    if want(n): f()

for n, f in [("grass_blades", grass), ("fern", fern), ("leaves", leaves), ("needles", needles), ("fir_branch", fir_branch), ("blueberry", blueberry), ("snow_pad", snow_pad), ("corn_leaf", corn_leaf), ("frost_pane", frost_pane), ("leaf_single", leaf_single), ("water", water)]:
    if want(n): f()
