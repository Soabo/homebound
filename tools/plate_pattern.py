"""Teller_Bayrisch (Christian 23.12.2026): Die KI hat das blaue Muster auf die Unterseite gemalt. Hier bekommt die Oberseite dieselben
Bildkoordinaten (senkrecht von unten durchgepaust). Aufruf: python3 -I tools/plate_pattern.py EIN.glb AUS.glb"""
import sys, numpy as np
from pygltflib import GLTF2
src, dst = sys.argv[1], sys.argv[2]
g = GLTF2().load(src); b = bytearray(g.binary_blob()); p = g.meshes[0].primitives[0]
def view(i):
    a = g.accessors[i]; v = g.bufferViews[a.bufferView]; dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a.componentType]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a.type]
    return np.frombuffer(b, dt, a.count * n, (v.byteOffset or 0) + (a.byteOffset or 0)).reshape(a.count, n)
P = view(p.attributes.POSITION); U = view(p.attributes.TEXCOORD_0); F = view(p.indices).reshape(-1, 3)
N = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
low = np.unique(F[N[:, 1] < -.3]); cu = U[low]
low = low[(cu[:, 0] < .58) & (cu[:, 1] > .48)]                      # die runde Insel mit dem Muster
X = np.c_[P[low][:, [0, 2]], np.ones(len(low))]; keep = np.ones(len(low), bool)
for _ in range(6):
    A, *_r = np.linalg.lstsq(X[keep], U[low][keep], rcond=None); e = np.linalg.norm(X @ A - U[low], axis=1); keep = e < max(.012, np.median(e) * 2.5)
print("Punkte", len(low), "passend", keep.sum(), "Fehler", e[keep].mean())
up = np.unique(F[N[:, 1] > .15]); side = np.unique(F[N[:, 1] <= .15]); shared = np.intersect1d(up, side)
print("oben", len(up), "geteilt", len(shared))
U2 = U.copy(); U2[up] = (np.c_[P[up][:, [0, 2]], np.ones(len(up))] @ A).astype(np.float32)
a = g.accessors[p.attributes.TEXCOORD_0]; v = g.bufferViews[a.bufferView]; o = (v.byteOffset or 0) + (a.byteOffset or 0)
b[o:o + U2.nbytes] = U2.astype(np.float32).tobytes(); g.set_binary_blob(bytes(b)); g.save(dst)
