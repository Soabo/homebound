# Christians Modelle vom 22.12.2026 aufbereiten: Grabsteine, Hängelampen, kleines Marterl, Nagelkiste, Perchtenmasken,
# Steinchen, Auspuff, Bürostuhl. Aufruf: python3 -I tools/pack_2212.py QUELLORDNER   (Dateien heißen wie in JOBS)
#  - Masken: hintere Kopfhälfte weg (Schnitt bei z = Z0). Hörner, die weiter nach hinten reichen, werden flach an die Wand gelegt.
#  - Lampen: Deckenrosette und Lampenkopf getrennt, die Kette dazwischen baut das Spiel in der nötigen Länge (PlaceDetail.pendant).
#  - Bürostuhl: Lehne und Unterteil getrennt (der Wechselbalg verdreht sie), reines Schwarz leicht aufgehellt.
#  - Bilder verkleinert (2048 ist für ein Steinchen Verschwendung).
import sys, os, io, struct, json, subprocess, tempfile
import numpy as np
from PIL import Image
SRC = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "models", "props")
TMP = tempfile.mkdtemp()


def load(f):
    b = open(f, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n]); o = 20 + n + 8

    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        dt = {5126: "f4", 5123: "u2", 5125: "u4"}[a["componentType"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        return np.frombuffer(b, dt, a["count"] * k, o + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    q = j["meshes"][0]["primitives"][0]
    m = j["materials"][0]
    pbr = m["pbrMetallicRoughness"]

    def img(ti):
        im = j["images"][j["textures"][ti]["source"]]; v = j["bufferViews"][im["bufferView"]]
        return Image.open(io.BytesIO(b[o + v.get("byteOffset", 0):][:v["byteLength"]])).convert("RGB")
    return dict(P=acc(q["attributes"]["POSITION"]).astype(np.float64), U=acc(q["attributes"]["TEXCOORD_0"]).astype(np.float64),
                F=acc(q["indices"]).reshape(-1, 3).astype(np.int64), col=img(pbr["baseColorTexture"]["index"]),
                mr=img(pbr["metallicRoughnessTexture"]["index"]))


def save(m, f):
    P = m["P"]; U = m["U"]; F = m["F"]
    used, inv = np.unique(F, return_inverse=True)
    P = P[used].astype("f4"); U = U[used].astype("f4"); F = inv.reshape(-1, 3).astype("u4")
    # weiche Normalen über gleiche Orte
    k = np.round(P * 1e5).astype(np.int64)
    _, w = np.unique(k, axis=0, return_inverse=True); w = w.reshape(-1)
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    N = np.zeros((w.max() + 1, 3))
    for c in range(3):
        np.add.at(N, w[F[:, c]], fn)
    N = N[w]; N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
    blobs = [P.tobytes(), N.astype("f4").tobytes(), U.tobytes(), F.tobytes()]
    for im, fmt in ((m["col"], "JPEG"), (m["mr"], "PNG")):
        bio = io.BytesIO(); im.save(bio, fmt, **({"quality": 90} if fmt == "JPEG" else {})); blobs.append(bio.getvalue())
    buf = b""; views = []
    for i, d in enumerate(blobs):
        buf += b"\0" * (-len(buf) % 4)
        views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(d)} | ({"target": 34963 if i == 3 else 34962} if i < 4 else {}))
        buf += d
    buf += b"\0" * (-len(buf) % 4)
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "mesh", "mesh": 0}],
         "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
         "accessors": [{"bufferView": 0, "componentType": 5126, "count": len(P), "type": "VEC3", "min": P.min(0).tolist(), "max": P.max(0).tolist()},
                       {"bufferView": 1, "componentType": 5126, "count": len(P), "type": "VEC3"},
                       {"bufferView": 2, "componentType": 5126, "count": len(P), "type": "VEC2"},
                       {"bufferView": 3, "componentType": 5125, "count": F.size, "type": "SCALAR"}],
         "bufferViews": views, "buffers": [{"byteLength": len(buf)}],
         "images": [{"bufferView": 4, "mimeType": "image/jpeg"}, {"bufferView": 5, "mimeType": "image/png"}],
         "samplers": [{"magFilter": 9729, "minFilter": 9987}],
         "textures": [{"source": 0, "sampler": 0}, {"source": 1, "sampler": 0}],
         "materials": [{"name": "PBR", "doubleSided": bool(m.get("double")), "pbrMetallicRoughness": {
             "baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 1}, "metallicFactor": 1.0, "roughnessFactor": 1.0}}]}
    js = json.dumps(g).encode(); js += b" " * (-len(js) % 4)
    with open(f, "wb") as fo:
        fo.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)))
        fo.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(buf), 0x004E4942) + buf)


def clip(m, ax, val, keep_above=True):
    """Netz an der Ebene ax = val sauber abschneiden (Dreiecke werden geteilt, Bildkoordinaten mitgeführt)."""
    s = 1.0 if keep_above else -1.0
    X = np.concatenate([m["P"], m["U"]], 1); F = m["F"]; d = (X[:, ax] - val) * s
    ins = d[F] >= 0; cnt = ins.sum(1)
    out = [X[F[cnt == 3]].reshape(-1, 5)]
    extra = []
    for f in F[(cnt > 0) & (cnt < 3)]:
        poly = []
        for i in range(3):
            a, b = f[i], f[(i + 1) % 3]
            if d[a] >= 0: poly.append(X[a])
            if (d[a] >= 0) != (d[b] >= 0): poly.append(X[a] + (X[b] - X[a]) * (d[a] / (d[a] - d[b])))
        for i in range(1, len(poly) - 1): extra += [poly[0], poly[i], poly[i + 1]]
    if extra: out.append(np.array(extra))
    V = np.concatenate(out)
    u, inv = np.unique(np.round(V, 6), axis=0, return_inverse=True)
    r = dict(m); r["P"] = u[:, :3]; r["U"] = u[:, 3:]; r["F"] = inv.reshape(-1, 3)
    return r


def mask(m, z0):
    P = m["P"].copy(); F = m["F"]
    if z0[1]:   # Hörner nach hinten: heller als das Fell
        T = np.asarray(m["col"]).astype(float); h, w = T.shape[:2]
        uv = m["U"][F].mean(1); lum = T[(uv[:, 1] * (h - 1)).astype(int), (uv[:, 0] * (w - 1)).astype(int)].mean(1)
        horn = (lum > 62) & (P[F].mean(1)[:, 1] > 0.1)
        # Ausreißer glätten: Mehrheit der Nachbarn (über gemeinsame Orte)
        _, wd = np.unique(np.round(P * 1e5).astype(np.int64), axis=0, return_inverse=True); wd = wd.reshape(-1)[F]
        for _ in range(6):
            s = np.zeros(wd.max() + 1); n = np.zeros(wd.max() + 1)
            for c in range(3): np.add.at(s, wd[:, c], horn); np.add.at(n, wd[:, c], 1)
            horn = (s / n)[wd].mean(1) > 0.5
        hv = np.zeros(len(P), bool); hv[F[horn]] = True
        back = hv & (P[:, 2] < z0[0])
        a = dict(m); a["F"] = F[horn]; b = dict(m); b["F"] = F[~horn]
        b = clip(b, 2, z0[0])
        Q = P.copy(); Q[back, 2] = z0[0] + (Q[back, 2] - z0[0]) * 0.12
        r = dict(m); r["P"] = np.concatenate([Q, b["P"]]); r["U"] = np.concatenate([m["U"], b["U"]])
        r["F"] = np.concatenate([a["F"], b["F"] + len(Q)])
        return r
    return clip(m, 2, z0[0])


def finish(m, name, tris, tex, double=False):
    m = dict(m); m["double"] = double
    raw = os.path.join(TMP, name + "_raw.glb"); red = os.path.join(TMP, name + "_red.glb"); save(m, raw)
    subprocess.run([sys.executable, os.path.join(HERE, "decimate_static.py"), raw, red, str(tris)], check=True, stdout=subprocess.DEVNULL)
    r = load(red); r["double"] = double
    r["col"] = r["col"].resize((tex, tex), Image.LANCZOS); r["mr"] = r["mr"].resize((tex // 2, tex // 2), Image.LANCZOS)
    save(r, os.path.join(OUT, name + ".glb"))
    print(name, len(r["F"]), "Dreiecke", os.path.getsize(os.path.join(OUT, name + ".glb")) // 1024, "KB", r["P"].min(0).round(3), r["P"].max(0).round(3))


L = lambda n: load(os.path.join(SRC, n + ".glb"))
only = sys.argv[2].split(",") if len(sys.argv) > 2 else []
want = lambda n: not only or n in only
for n, t, x in [("grave_1", 2500, 1024), ("grave_2", 3000, 1024), ("grave_3", 6000, 1024), ("marterl_small", 6000, 1024),
                ("nail_box", 5000, 1024), ("pebble", 400, 512), ("exhaust", 2000, 1024)]:
    if want(n): finish(L(n), n, t, x)
if want("mask"):
    finish(mask(L("mask_1"), (-0.05, True)), "perchta_mask_1", 6000, 1024, True)
    finish(mask(L("mask_2"), (-0.05, False)), "perchta_mask_2", 6000, 1024, True)
if want("lamp"):
    for n, cut_top, cut_head, t in [("lamp_farm", 0.86, -0.13, 4000), ("lamp_plain", 0.90, -0.49, 2500)]:
        m = L(n)
        finish(clip(m, 1, cut_head, False), n + "_head", t, 1024, True)
        finish(clip(m, 1, cut_top, True), n + "_top", 300, 256)
if want("chair"):
    m = L("office_chair")
    a = np.asarray(m["col"]).astype(float); m["col"] = Image.fromarray((26 + a * (229 / 255)).astype(np.uint8))
    def join(x, y):
        r = dict(x); r["P"] = np.concatenate([x["P"], y["P"]]); r["U"] = np.concatenate([x["U"], y["U"]])
        r["F"] = np.concatenate([x["F"], y["F"] + len(x["P"])]); return r
    rear = clip(m, 2, -0.1, False)
    finish(clip(rear, 1, -0.3), "office_chair_back", 2200, 1024)
    finish(join(clip(m, 2, -0.1), clip(rear, 1, -0.3, False)), "office_chair_base", 3300, 1024)
# Christians Modelle vom 23.12.2026: Schneemann, Alien-Schneemann (flache Bodenplatte der KI weg), Wolpertinger
if only:
    for n, t, x, y0 in [("snowman", 8000, 1024, -0.965), ("snowman_alien", 8000, 1024, -0.965), ("wolpertinger", 9000, 1024, None)]:
        if n in only: finish(L(n) if y0 is None else clip(L(n), 1, y0), n, t, x)
