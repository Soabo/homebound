"""Hand aus einem Stück (Christian 23.12.2026: „Ich hätte gerne schönere Hände“ – „Mach mal nen Versuch“).
Formt eine rechte Hand als glatte Fläche (Abstandsfunktion) genau um die Gelenke von HandRig, rechnet die Gewichte für die Knochen aus
und backt die Haut aus zwei Fotos (dorsal.png Handrücken, palm.png Handfläche; beide mit Z-Image erzeugt, Daumen links).
Aufruf: python3 -I tools/hand/hand_build.py PROJEKT   → /tmp/hand/hand.json (liest scripts/dev/hand_import.gd) + assets/textures/hand/*.png
Maße (FINGERS, THUMB_*) müssen mit HandRig übereinstimmen. Ursprung = Handgelenk, Finger nach -z, Handrücken +y, Daumen bei -x."""
import sys, json, numpy as np, cv2, xatlas, pymeshlab
from skimage import measure
from scipy import ndimage as ndi
from scipy.interpolate import RBFInterpolator
P = sys.argv[1]; HERE = P + "/tools/hand/"
FING = [(-.0290, .003, (.040, .025, .021), .0112), (-.0095, 0., (.044, .029, .022), .0116), (.0100, .003, (.040, .027, .021), .0110), (.0285, .010, (.031, .020, .018), .0098)]
TL = (.042, .032, .026); TR = (.0135, .0112, .0102); TB = (-.033, -.006, -.022); PL = .090
REST_F = [30, 32, 18]; REST_S = [17, 5, -7, -20]; REST_T = [40, 20, -30, 16, 20]
rad = np.deg2rad
THUMB_ROLL = (-30, -70, -92)      # Christian 23.12. „Check nochmal den Daumen“: Nagel zeigt schräg nach außen statt vom Betrachter weg (je Glied, Grad um die Längsachse)
def Rx(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Ry(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def Rz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def euler(x, y, z): return Ry(y) @ Rx(x) @ Rz(z)      # Godot: YXZ
def T(R, p): m = np.eye(4); m[:3, :3] = R; m[:3, 3] = p; return m
# ---------- Knochen in der Ruhehaltung: 0 = Handfläche, dann je Kette 3 Gelenke (Finger 1..12, Daumen 13..15)
G = [np.eye(4)]; LEN = [0]
for i, (x, z, l, r) in enumerate(FING):
    m = T(euler(-rad(REST_F[0]), rad(REST_S[i]), 0), (x, 0, -PL + z)); G.append(m)
    m = m @ T(Rx(-rad(REST_F[1])), (0, 0, -l[0])); G.append(m); m = m @ T(Rx(-rad(REST_F[2])), (0, 0, -l[1])); G.append(m); LEN += list(l)
m = T(euler(-rad(REST_T[0]), rad(REST_T[1]), rad(REST_T[2])), TB); G.append(m)
m = m @ T(Rx(rad(REST_T[3])), (0, 0, -TL[0])); G.append(m); m = m @ T(Rx(rad(REST_T[4])), (0, 0, -TL[1])); G.append(m); LEN += list(TL)
# ---------- Form
H = .00115
lo = np.array([-.092, -.105, -.215]); hi = np.array([.082, .040, .078]); n = np.ceil((hi - lo) / H).astype(int)
X = np.stack(np.meshgrid(*[lo[k] + H * np.arange(n[k]) for k in range(3)], indexing="ij"), -1).astype(np.float32)
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def loc(M): Mi = np.linalg.inv(M).astype(np.float32); return X @ Mi[:3, :3].T + Mi[:3, 3]
def cone(q, a, b, ra, rb, sy=1.):      # Kapsel mit zwei Radien, in y gestaucht
    a, b = np.array(a, np.float32), np.array(b, np.float32); s = np.array([1, 1 / sy, 1], np.float32); p = (q - a) * s; d = (b - a) * s
    t = np.clip((p @ d) / (d @ d), 0, 1); return np.linalg.norm(p - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
def ell(q, c, r): r = np.array(r, np.float32); k = np.linalg.norm((q - np.array(c, np.float32)) / r, axis=-1); return (k - 1) * r.min()
palm = cone(X, (-.004, -.001, .010), (.004, -.001, .010), .0245, .0245, .74)                                    # Handgelenk
palm = smin(palm, cone(X, (0, -.001, .012), (0, -.001, .072), .0270, .0285, .72), .010)                          # Unterarm
for i, (x, z, l, r) in enumerate(FING):                                                                         # Mittelhand
    palm = smin(palm, cone(X, (x * .52, .0005, -.008), (x * .97, .0005 if i < 3 else -.0015, -PL + z), .0135, r * 1.13, .98), .009)
palm = smin(palm, ell(X, (-.017, -.0100, -.034), (.0185, .0125, .029)), .010)                                    # Daumenballen
palm = smin(palm, ell(X, (.0255, -.0075, -.036), (.0125, .0115, .033)), .010)                                   # Kleinfingerballen
palm = smin(palm, ell(X, (.001, -.0070, -.083), (.036, .0080, .012)), .008)                                     # Polster unter den Knöcheln
palm = -smin(-palm, ell(X, (.004, -.0245, -.050), (.013, .0100, .024)), .008)                                   # Mulde
for i, (x, z, l, r) in enumerate(FING):                                                                         # Sehnen, Knöchel
    palm = smin(palm, cone(X, (x * .35, .0120, -.022), (x * .97, .0118 if i < 3 else .0095, -PL + z + .012), .0014, .0019), .0055)
    palm = smin(palm, ell(X, (x, .0052 if i < 3 else .0035, -PL + z + .001), (.0080, .0082, .0095)), .006)
digits = []
for i, (x, z, l, r) in enumerate(FING):
    q = loc(G[1 + 3 * i]); d = cone(q, (0, -.0006, .004), (0, -.0003, -l[0]), r * 1.07, r * .93, .96); d = smin(d, ell(q, (0, -.0032, -l[0] * .60), (r * .92, r * .82, l[0] * .33)), .004)
    q = loc(G[2 + 3 * i]); d = smin(d, cone(q, (0, 0, 0), (0, 0, -l[1]), r * .93, r * .84, .95), .003); d = smin(d, ell(q, (0, r * .16, .0005), (r * .93, r * .90, r * .82)), .003); d = smin(d, ell(q, (0, -.0024, -l[1] * .52), (r * .84, r * .78, l[1] * .36)), .003)
    q = loc(G[3 + 3 * i]); e = l[2] - r * .74; d = smin(d, cone(q, (0, 0, 0), (0, -.0008, -e), r * .84, r * .74, .90), .003); d = smin(d, ell(q, (0, -.0022, -l[2] * .55), (r * .80, r * .72, l[2] * .46)), .003)
    digits.append(d)
TG = [G[13 + k] @ T(Rz(rad(THUMB_ROLL[k])), (0, 0, 0)) for k in range(3)]      # gedrehte Form- und Bildachsen, die Gelenke selbst bleiben
q = loc(TG[0]); th = cone(q, (0, 0, .002), (0, 0, -TL[0]), .0140, TR[1] * 1.12, 1.); th = smin(th, ell(q, (0, .003, -.018), (.0145, .0125, .022)), .008)
q = loc(TG[1]); th = smin(th, cone(q, (0, 0, 0), (0, 0, -TL[1]), TR[1] * 1.12, TR[1] * .90, .92), .004); th = smin(th, ell(q, (0, .0025, -TL[1] * .48), (TR[1] * .98, TR[1] * .88, TL[1] * .36)), .004); th = smin(th, ell(q, (0, -.0022, -TL[1]), (TR[1] * .92, TR[1] * .86, .008)), .003)
q = loc(TG[2]); e = TL[2] - TR[2] * .80; th = smin(th, cone(q, (0, 0, 0), (0, .0012, -e), TR[2] * .98, TR[2] * .84, .76), .003); th = smin(th, ell(q, (0, .0030, -TL[2] * .50), (TR[2] * 1.10, TR[2] * .72, TL[2] * .46)), .003)
NAIL = [(G[3 + 3 * i], 1., FING[i][2][2], FING[i][3] * .74) for i in range(4)] + [(TG[2], -1., TL[2], TR[2] * .84)]
def nail_xy(q, sg, l, r): return q[..., 0] / (r * .74), (-q[..., 2] - l * .70) / (l * .27)      # Nagel in eigenen Koordinaten -1..1
f = palm
for d in digits: f = smin(f, d, .0045)
f = smin(f, th, .010)
for M, sg, l, rr in NAIL:      # Nagelbett leicht abgeflacht mit feiner Kante
    q = loc(M); nx, nz = nail_xy(q, sg, l, rr); inside = np.clip(1.25 - np.maximum(np.abs(nx), np.abs(nz)), 0, 1) * (q[..., 1] * sg > 0); f = f + .0007 * np.clip(inside * 4, 0, 1)
a = np.array(G[14][:3, 3]); web = cone(X, a * .55 + np.array([-.0215, -.004, -.060]) * .45, (-.0225, -.0035, -.052), .0068, .0090, .9); f = smin(f, web, .012)   # Schwimmhaut zum Zeigefinger
f = ndi.gaussian_filter(f, .7)
V, F, _, _ = measure.marching_cubes(f, 0.); V = V * H + lo; F = F[:, ::-1]
ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(V, F)); ms.apply_coord_taubin_smoothing(stepsmoothnum=8)
ms.meshing_decimation_quadric_edge_collapse(targetfacenum=11000, preservenormal=True, qualitythr=.5); ms.meshing_remove_unreferenced_vertices()
V, F = ms.current_mesh().vertex_matrix(), ms.current_mesh().face_matrix()
FN = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
if (FN * (V[F].mean(1) - np.array([0, 0, .03]))).sum() < 0: F = F[:, ::-1]; FN = -FN
def vnorm(V, F, FN): N = np.zeros_like(V); [np.add.at(N, F[:, k], FN) for k in range(3)]; return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)
N = vnorm(V, F, FN); print("Netz", len(V), len(F), "max", V.min(0).round(3), V.max(0).round(3))
# ---------- Gewichte: 0 Handfläche | je Gelenk j (1..15): j = Knochen, 15 + j = halber Knochen (dreht nur die Hälfte mit)
def chain(c, V):      # nächster Punkt auf der Kette: Abstand/Radius und Bogenlänge ab dem ersten Gelenk (negativ = davor)
    b = 1 + 3 * c; rr = [FING[c][3]] * 3 if c < 4 else TR; best = np.full(len(V), 1e9); arc = np.zeros(len(V)); s0 = 0.
    for k in range(3):
        q = (V - G[b + k][:3, 3]) @ G[b + k][:3, :3]; l = LEN[b + k]; t = -q[:, 2]; tc = np.clip(t, -.04 if k == 0 else 0, l); d = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2 + (t - tc) ** 2) / rr[k]
        u = d < best; best = np.where(u, d, best); arc = np.where(u, s0 + tc, arc); s0 += l
    return best, arc
W = np.zeros((len(V), 31)); D = []; A = []
for c in range(5): d, s = chain(c, V); D.append(d); A.append(s)
D = np.array(D); A = np.array(A); own = np.exp(-(D - D.min(0)) * 7.) ; own /= own.sum(0)
BW = [(.012, .0075, .0060)] * 4 + [(.015, .0085, .0075)]
for c in range(5):
    b = 1 + 3 * c; w = np.zeros((len(V), 31)); w[:, 0] = 1; s0 = 0.
    for k in range(3):
        x = np.clip((A[c] - s0) / BW[c][k], -1, 1); x = x * (1.5 - .5 * x * x); child = np.maximum(x, 0); half = 1 - np.abs(x); mv = (child + half)[:, None]
        w *= 1 - mv; w[:, b + k] += child; w[:, 15 + b + k] += half; s0 += LEN[b + k]
    if c == 4: far = np.clip((D[4] - 1.25) / .9, 0, 1)[:, None]; w *= 1 - far; w[:, 0] += far[:, 0]      # der Ballen zieht weich mit
    W += w * own[c][:, None]
W[V[:, 2] > .0] = np.eye(31)[0]
W = np.c_[W, np.zeros((len(V), 2))]; x = np.clip((V[:, 2] - .012) / .022, -1, 1)      # 31 = Unterarm (bleibt im Ärmel), 32 = halbes Handgelenk
ar, ha = np.maximum(x, 0), 1 - np.abs(x); W *= (1 - ar - ha)[:, None]; W[:, 31] += ar; W[:, 32] += ha
E = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); deg = np.bincount(E.ravel(), minlength=len(V))[:, None]
for _ in range(5): S = np.zeros_like(W); np.add.at(S, E[:, 0], W[E[:, 1]]); np.add.at(S, E[:, 1], W[E[:, 0]]); W = .5 * W + .5 * S / deg
# ---------- Bild: jeder Punkt findet über seine Knochen die Stelle im Foto
LM = {'d': {'f': [[(425, 480), (409, 320), (411, 228), (410, 150)], [(520, 495), (517, 303), (528, 190), (533, 102)], [(601, 508), (620, 343), (632, 237), (637, 149)], [(683, 550), (716, 418), (740, 345), (754, 263)]],
            't': [(415, 750), (328, 628), (258, 505), (207, 426)], 'w': [(436, 800), (652, 800), (432, 1005), (652, 1005)], 'hw': [33, 36, 33, 28, 37]},
      'p': {'f': [[(437, 480), (408, 308), (388, 228), (371, 113)], [(546, 465), (543, 285), (540, 182), (541, 61)], [(634, 478), (658, 318), (674, 222), (684, 108)], [(712, 530), (772, 405), (803, 345), (834, 243)]],
            't': [(450, 770), (345, 660), (255, 545), (156, 478)], 'w': [(455, 862), (688, 862), (448, 1010), (686, 1010)], 'hw': [36, 36, 35, 30, 44]}}
SK = np.array([[-.0285, .012], [.0285, .012], [-.029, .072], [.029, .072]])
def photo(name):
    im = cv2.imread(HERE + name).astype(np.float32); lab = cv2.cvtColor((im / 255), cv2.COLOR_BGR2LAB); m = (lab[..., 1] > 6.0) & (lab[..., 2] > 5.0)
    m = ndi.binary_opening(m, iterations=3); l, _ = ndi.label(m); m = l == (1 + np.argmax(np.bincount(l.ravel())[1:])); m = ndi.binary_fill_holes(ndi.binary_closing(m, iterations=6)); m = ndi.binary_erosion(m, iterations=7)
    idx = ndi.distance_transform_edt(~m, return_distances=False, return_indices=True); return im[idx[0], idx[1]], m
def to_photo(k, V, W):
    lm = LM[k]; out = np.zeros((len(V), 2)); tot = np.zeros(len(V)); B = W[:, :16].copy(); B[:, 0] += W[:, 31] + W[:, 32]
    for j in range(1, 16): B[:, j] += W[:, 15 + j] * .5; par = 0 if (j - 1) % 3 == 0 else j - 1; B[:, par] += W[:, 15 + j] * .5
    src = np.array([[x, -PL + z] for x, z, _, _ in FING] + [[-.036, -.030]] + SK.tolist() + [[-.040, -.075], [.043, -.045]]); dst = np.array([c[0] for c in lm['f']] + [lm['t'][0]] + lm['w'] + ([(388, 545), (700, 660)] if k == 'd' else [(405, 560), (748, 650)]), float)
    pal = RBFInterpolator(src, dst, kernel="thin_plate_spline", smoothing=1e-9)(V[:, [0, 2]]); out += pal * B[:, :1]
    for c in range(5):
        pts = lm['f'][c] if c < 4 else lm['t']; r = FING[c][3] if c < 4 else TR[1]
        for q in range(3):
            j = 1 + 3 * c + q; M = G[j] if c < 4 else TG[q]; L = (V - M[:3, 3]) @ M[:3, :3]; a, b = np.array(pts[q], float), np.array(pts[q + 1], float); u = (b - a) / np.linalg.norm(b - a); v = np.array([-u[1], u[0]])
            lat = L[:, 0] * (1 if c < 4 else -1) / r; along = -L[:, 2] / LEN[j]
            out += (a + (b - a) * along[:, None] * (1 if q < 2 else .97) + v * lat[:, None] * lm['hw'][c] * .90) * B[:, j:j + 1]
    return out
def thumb_photo():      # Daumenrücken: im Foto halb verdeckt und schattig – Haut vom Mittelfinger (gleiche Falten, ganzer Nagel)
    pts = LM['d']['f'][1]; out = np.zeros((len(V), 2)); w = np.zeros(len(V))
    for q, (pa, pb) in enumerate(((None, None), (pts[1], pts[2]), (pts[2], pts[3]))):
        if q == 0: continue
        L = (V - TG[q][:3, 3]) @ TG[q][:3, :3]; a, b = np.array(pa, float), np.array(pb, float); u = (b - a) / np.linalg.norm(b - a); v = np.array([-u[1], u[0]]); B = W[:, 13 + q] + W[:, 28 + q] * (.5 if q == 1 else .5) + (W[:, 30] * .5 if q == 1 else 0) + 1e-6
        out += (a + (b - a) * (-L[:, 2] / TL[q])[:, None] + v * (-L[:, 0] / TR[1])[:, None] * 35 * .92) * B[:, None]; w += B
    return out / w[:, None], np.clip(W[:, 14] + W[:, 15] + W[:, 30] + W[:, 29] * .6, 0, 1)
up = N[:, 1].copy()
for c in range(5):
    for q in range(3):
        j = 1 + 3 * c + q; w = W[:, j] + W[:, 15 + j]; up = up * (1 - w) + (N @ (G[j] if c < 4 else TG[q])[:3, 1]) * (1 if c < 4 else -1) * w      # Handrücken- oder Innenseite, im Finger gemessen
def spread(a, n):
    for _ in range(n): S = np.zeros(len(V)); np.add.at(S, E[:, 0], a[E[:, 1]]); np.add.at(S, E[:, 1], a[E[:, 0]]); a = .5 * a + .5 * S / deg[:, 0]
    return a
up = spread(up, 6)
# Kälte-Röte: Fingerkuppen, Knöchel, Daumenspitze
cold = np.zeros(len(V))
for c in range(5):
    for q in range(3):
        M = G[1 + 3 * c + q]; L = (V - M[:3, 3]) @ M[:3, :3]; cold = np.maximum(cold, np.exp(-((L ** 2).sum(1)) / .0085 ** 2) * (.75 if q < 2 else .5) * (up > -.2))
    M = G[3 + 3 * c]; L = (V - M[:3, 3]) @ M[:3, :3]; cold = np.maximum(cold, np.clip((-L[:, 2] / LEN[3 + 3 * c] - .25) * 1.6, 0, 1) * (W[:, 3 + 3 * c] > .4))
cold = np.clip(spread(cold, 4), 0, 1)
SZ = 2048
at = xatlas.Atlas(); at.add_mesh(V.astype(np.float32), F.astype(np.uint32), N.astype(np.float32)); co = xatlas.ChartOptions(); co.max_iterations = 4; co.normal_deviation_weight = 1.0; co.max_cost = 6.0
po = xatlas.PackOptions(); po.resolution = SZ; po.padding = 8; po.bilinear = True; at.generate(co, po); vm, ix, uv = at[0]; print("Bildinseln", at.chart_count, "Punkte", len(vm))
Pd, md = photo("dorsal.png"); Pp, mp = photo("palm.png")
def even(im, m):      # Beleuchtung des Fotos herausnehmen: Schattenflecken zählen nicht als Haut, Helligkeit stark, Farbe schwächer angleichen
    lum = cv2.GaussianBlur(cv2.cvtColor(im, cv2.COLOR_BGR2GRAY), (0, 0), 4); m = m & (lum > .66 * np.median(lum[m])); m = ndi.binary_erosion(ndi.binary_opening(m, iterations=2), iterations=3)
    idx = ndi.distance_transform_edt(~m, return_distances=False, return_indices=True); im = im[idx[0], idx[1]]; mean = im[m].mean(0)
    def bl(x, sg): w = m.astype(np.float32); return cv2.GaussianBlur(x * w, (0, 0), sg) / (cv2.GaussianBlur(w, (0, 0), sg) + 1e-3)
    g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY); L = (g[m].mean() / np.maximum(bl(g, 26), 20)) ** .85; im = im * L[..., None]
    C = np.stack([(mean[k] / np.maximum(bl(im[..., k], 60), 10)) ** .7 for k in range(3)], -1); return cv2.GaussianBlur(im * C, (0, 0), .5)
Pd, Pp = even(Pd, md), even(Pp, mp); md_, mp_ = Pd[md].mean(0), Pp[mp].mean(0); Pp = Pp * (md_ / mp_) ** .75
cd, cp = to_photo('d', V, W), to_photo('p', V, W); ct, wt = thumb_photo(); wt = spread(wt, 5)
tex = np.zeros((SZ, SZ, 3), np.float32); hit = np.zeros((SZ, SZ), bool); at_ = np.zeros((SZ, SZ, 11), np.float32); val = np.c_[cd, cp, up, ct, wt, V].astype(np.float32)[vm]; pix = uv * SZ - .5
for t in ix:
    p = pix[t]; x0, y0 = np.floor(p.min(0)).astype(int); x1, y1 = np.ceil(p.max(0)).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, SZ - 1), min(y1, SZ - 1)
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); d = (p[1, 0] - p[0, 0]) * (p[2, 1] - p[0, 1]) - (p[2, 0] - p[0, 0]) * (p[1, 1] - p[0, 1])
    if abs(d) < 1e-9: continue
    b1 = ((gx - p[0, 0]) * (p[2, 1] - p[0, 1]) - (p[2, 0] - p[0, 0]) * (gy - p[0, 1])) / d; b2 = ((p[1, 0] - p[0, 0]) * (gy - p[0, 1]) - (gx - p[0, 0]) * (p[1, 1] - p[0, 1])) / d; b0 = 1 - b1 - b2
    k = (b0 > -.02) & (b1 > -.02) & (b2 > -.02); at_[gy[k], gx[k]] = b0[k][:, None] * val[t[0]] + b1[k][:, None] * val[t[1]] + b2[k][:, None] * val[t[2]]; hit[gy[k], gx[k]] = True
def samp(im, xy): return cv2.remap(im, xy[..., 0].astype(np.float32), xy[..., 1].astype(np.float32), cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
def relief(im): g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY); return (cv2.GaussianBlur(g, (0, 0), .8) - cv2.GaussianBlur(g, (0, 0), 9)) / (cv2.GaussianBlur(g, (0, 0), 9) + 1)
w = np.clip(at_[..., 4] * 1.25 + .5, 0, 1); w = (w * w * (3 - 2 * w))[..., None]
tw = at_[..., 7:8]; tw = tw * tw * (3 - 2 * tw)
D_ = samp(Pd, at_[..., :2]) * (1 - tw) + samp(Pd, at_[..., 5:7]) * tw; rd = samp(relief(Pd), at_[..., :2]) * (1 - tw[..., 0]) + samp(relief(Pd), at_[..., 5:7]) * tw[..., 0]; rp = samp(relief(Pp), at_[..., 2:4])
tex = D_ * w + samp(Pp, at_[..., 2:4]) * (1 - w); hgt = rd * w[..., 0] + rp * (1 - w[..., 0])
# ---------- Masken für Schmutz (R), Blut (G), Falten und Nagelrand (B), Tropfen/Schnee (A) – Rauschen im Raum, darum ohne Nähte
XYZ = at_[..., 8:11]
def noise(sc, seed):
    g = np.random.default_rng(seed).random((48, 48, 48)).astype(np.float32); q = (XYZ / sc) % 48; return ndi.map_coordinates(g, [q[..., k].ravel() for k in range(3)], order=1, mode="grid-wrap").reshape(SZ, SZ)
def fbm(sc, seed): return (noise(sc, seed) * .5 + noise(sc / 2.1, seed + 1) * .28 + noise(sc / 4.3, seed + 2) * .15 + noise(sc / 9, seed + 3) * .07)
def eq(a): o = np.zeros_like(a); k = hit; o[k] = np.interp(a[k], np.quantile(a[k], np.linspace(0, 1, 257)), np.linspace(0, 1, 257)); return o      # gleichmäßig 0..1: Schwelle = Anteil der Haut
nail = np.zeros((SZ, SZ), np.float32)
for M, sg, l, rr in NAIL:
    q = (XYZ - M[:3, 3].astype(np.float32)) @ M[:3, :3].astype(np.float32); nx, nz = nail_xy(q, sg, l, rr); ok = (q[..., 1] * sg > .001) & (np.abs(nx) < 1.6) & (np.abs(nz) < 1.6)
    d = np.maximum(np.abs(nx), np.where(nz < 0, np.sqrt(nx ** 2 + nz ** 2), np.abs(nz))); nail = np.maximum(nail, np.where(ok, np.exp(-((d - 1.02) / .12) ** 2) * np.where(nz > .5, 1., .7), 0))
crease = np.clip(-hgt * 9 - .05, 0, 1)
palmside = 1 - w[..., 0]
mR = eq(fbm(.016, 5) + palmside * .10 + crease * .22 + nail * .3); mG = eq(fbm(.022, 40) + (noise(.0045, 60) > .80) * .16 + palmside * .05); mB = np.clip(np.maximum(crease, nail), 0, 1); mA = eq(fbm(.0045, 80) + w[..., 0] * .12)
masks = np.stack([mR, mG, mB, mA], -1)
idx = ndi.distance_transform_edt(~hit, return_distances=False, return_indices=True); tex = np.clip(tex[idx[0], idx[1]], 0, 255); masks = masks[idx[0], idx[1]]; hgt = np.clip(hgt[idx[0], idx[1]], -.25, .18)
gy, gx = np.gradient(cv2.GaussianBlur(hgt, (0, 0), 1.0)); K = 14.; nm = np.stack([-gx * K, gy * K, np.ones_like(gx)], -1); nm /= np.linalg.norm(nm, axis=-1, keepdims=True); edge = ndi.binary_erosion(hit, iterations=2); nm[~edge] = (0, 0, 1)
out = P + "/assets/textures/hand/"; half = lambda a: cv2.resize(a, (1024, 1024), interpolation=cv2.INTER_AREA)
cv2.imwrite(out + "hand_masks.png", (half(masks)[..., [2, 1, 0, 3]] * 255).astype(np.uint8)); cv2.imwrite(out + "hand_albedo.png", half(tex).astype(np.uint8)); cv2.imwrite(out + "hand_normal.png", (half(nm)[..., ::-1] * 127.5 + 127.5).astype(np.uint8))
# ---------- Ausgabe: höchstens 4 Knochen je Punkt
o = np.argsort(-W, 1)[:, :4]; ww = np.take_along_axis(W, o, 1); ww /= ww.sum(1, keepdims=True)
g = lambda a, d=6: np.round(np.asarray(a, float).ravel(), d).tolist()
json.dump({"v": g(V[vm]), "n": g(N[vm], 4), "uv": g(uv), "bones": o[vm].ravel().tolist(), "weights": g(ww[vm], 4), "idx": ix.ravel().tolist(), "cold": g(cold[vm], 3), "rest_f": REST_F, "rest_s": REST_S, "rest_t": REST_T}, open("/tmp/hand/hand.json", "w"))
print("fertig")
