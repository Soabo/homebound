# Einfache Busch-Form für die Entfernung (BushLod, Christian 23.12.): kleiner Kern (von bake_lowpoly.py) + lose, vergrößerte
# Blätter aus dem feinen Busch, damit der Umriss zottig bleibt. Farbe der Blätter: Bildstelle des nächsten Kern-Dreiecks.
# Aufruf: python3 tools/bush_far.py KERN.glb FEIN.glb ZIEL.glb [BLÄTTER=220] [KERN_GRÖSSE=0.92] [BLATT_GRÖSSE=2.3]
import sys, numpy as np, trimesh
from scipy.spatial import cKDTree
core_f, fine_f, dst = sys.argv[1:4]
count = int(sys.argv[4]) if len(sys.argv) > 4 else 220
shrink = float(sys.argv[5]) if len(sys.argv) > 5 else 0.92
grow = float(sys.argv[6]) if len(sys.argv) > 6 else 2.3
rng = np.random.default_rng(23)
def load(f):
	return trimesh.load(f, process=False).to_geometry() if hasattr(trimesh.Scene, "to_geometry") else trimesh.load(f, process=False, force="mesh")
core, fine = load(core_f), load(fine_f)
T = core.triangles.copy(); UV = np.asarray(core.visual.uv)[core.faces]
L = fine.triangles
box = fine.bounds; mid = box.mean(axis=0); half = (box[1] - box[0]) / 2
c = L.mean(axis=1); rel = (c - mid) / half; rad = np.linalg.norm(rel, axis=1)
area = trimesh.triangles.area(L)
# außen liegende Blätter bevorzugen, gleichmäßig über Richtungen verteilt; Unterseite auslassen
w = np.clip(rad, 0, None) ** 6 * np.sqrt(area) * (rel[:, 1] > -0.75)
order = rng.choice(len(L), size=min(len(L), count * 6), replace=False, p=w / w.sum())
picked = []; dirs = []
for need in (0.985, 0.97, 0.94, 0.0):
	for i in order:
		if len(picked) >= count: break
		if i in picked: continue
		d = rel[i] / max(rad[i], 1e-6)
		if dirs and need > 0 and np.max(np.array(dirs) @ d) > need: continue
		picked.append(i); dirs.append(d)
leaves = []; luv = []
tree = cKDTree(T.mean(axis=1))
size = np.sqrt(np.median(area[picked]))
for i in picked:
	t = L[i]; m = t.mean(axis=0)
	g = grow * np.clip(size / np.sqrt(area[i]), 0.6, 2.2)      # Splitter mehr, große Blätter weniger vergrößern
	leaves.append(np.clip(m + (t - m) * g, box[0], box[1])); luv.append(UV[tree.query(m)[1]])
T = mid + (T - mid) * np.array([shrink, 1.0 - (1.0 - shrink) * 0.5, shrink])
P = np.vstack([T.reshape(-1, 3), np.array(leaves).reshape(-1, 3)]); U = np.vstack([UV.reshape(-1, 2), np.array(luv).reshape(-1, 2)])
m = trimesh.Trimesh(P, np.arange(len(P)).reshape(-1, 3), process=False)
m.visual = trimesh.visual.TextureVisuals(uv=U, material=core.visual.material)
trimesh.Scene(m).export(dst)
print(dst, len(P) // 3, "Dreiecke, Maße", m.extents.round(3), "fein", fine.extents.round(3))
