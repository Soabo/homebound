"""Entfernt die Bodenplatte, die die KI-Modellierung unter manche Modelle legt (Christian 20.12.2026: Geschenke „haben einen seltsamen
Boden … Entferne diesen bitte“). Die Platte ist flach, liegt ganz unten und ragt weit über das eigentliche Ding hinaus.
Vorgehen: Dreiecke, die ganz in der untersten Schicht liegen UND außerhalb des Umrisses des Dings (Umriss = Ausdehnung aller Punkte
oberhalb der Schicht, etwas erweitert), fallen weg; ebenso die Unterseite der Platte. Aufruf: python3 tools/strip_floor.py EIN.glb AUS.glb [schicht=0.06]"""
import sys, numpy as np
from pygltflib import GLTF2
src, dst = sys.argv[1], sys.argv[2]
layer = float(sys.argv[3]) if len(sys.argv) > 3 else 0.06
g = GLTF2().load(src)
blob = bytearray(g.binary_blob())
p = g.meshes[0].primitives[0]
def view(i):
    a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
    dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a.type]
    off = (bv.byteOffset or 0) + (a.byteOffset or 0)
    return np.frombuffer(bytes(blob), dt, count=a.count * n, offset=off).reshape(a.count, n), a, bv, dt
P, _, _, _ = view(p.attributes.POSITION)
F, fa, fbv, fdt = view(p.indices)
F = F.reshape(-1, 3)
y0 = P[:, 1].min()
h = P[:, 1].max() - y0
top = y0 + h * layer
body = P[P[:, 1] > top + h * 0.05]
lo = body[:, [0, 2]].min(axis=0) - 0.02 * h
hi = body[:, [0, 2]].max(axis=0) + 0.02 * h
tri = P[F]                                   # (n,3,3)
flat = (tri[:, :, 1] <= top).all(axis=1)
c = tri[:, :, [0, 2]].mean(axis=1)
outside = ((c < lo) | (c > hi)).any(axis=1)
# Dreiecke der Platte, die unter das Ding reichen, aber über den Umriss hinausragen
reach = ((tri[:, :, [0, 2]] < lo) | (tri[:, :, [0, 2]] > hi)).any(axis=(1, 2))
drop = flat & (outside | reach)
keep = F[~drop].astype(fdt).reshape(-1)
print("Dreiecke: %d, davon Bodenplatte entfernt: %d" % (len(F), int(drop.sum())))
off = (fbv.byteOffset or 0) + (fa.byteOffset or 0)
blob[off:off + keep.nbytes] = keep.tobytes()
fa.count = int(keep.size)
g.set_binary_blob(bytes(blob))
g.save(dst)
