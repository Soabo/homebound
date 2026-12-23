# Macht aus einem fein aufgelösten, texturierten GLB ein Modell mit wenigen Dreiecken und BACKT die Farbe neu
# (Christian 17.12.: seit den 15.12.-Modellen nur noch 40–50 Bilder/s – die Büsche hatten 10 000–33 000 Dreiecke je Stück,
# zusammen über 38 Mio. Dreiecke im Bild). decimate_static.py kann Laub mit vielen Bildteilen nicht weiter verkleinern,
# ohne die Textur zu zerstören. Hier: Form ohne Rücksicht auf die Bildteile verkleinern, jedes neue Dreieck bekommt
# einen eigenen Platz in einem neuen Bild, und MeshLab überträgt die Farbe vom Original (nächste Stelle) hinein.
# Nur die Farbe (kein Normalenbild) – für Laub reicht das.
# Aufruf: python3 tools/bake_lowpoly.py QUELLE ZIEL DREIECKE [BILDGRÖSSE=2048] [SUCHWEITE_PROZENT=3]
import sys, os, io, tempfile, numpy as np, trimesh, pymeshlab
from pygltflib import GLTF2
from PIL import Image
src, dst, target = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), int(sys.argv[3])
tex_size = int(sys.argv[4]) if len(sys.argv) > 4 else 2048
g = GLTF2().load(src)
blob = g.binary_blob()


def read(i):
	a = g.accessors[i]; bv = g.bufferViews[a.bufferView]
	dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}[a.componentType]
	n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a.type]
	off = (bv.byteOffset or 0) + (a.byteOffset or 0)
	st = bv.byteStride or np.dtype(dt).itemsize * n
	raw = np.frombuffer(blob, np.uint8, count=st * (a.count - 1) + np.dtype(dt).itemsize * n, offset=off)
	out = np.lib.stride_tricks.as_strided(raw, shape=(a.count, np.dtype(dt).itemsize * n), strides=(st, 1)).copy()
	return out.view(dt).reshape(a.count, n)


p = g.meshes[0].primitives[0]
P = read(p.attributes.POSITION).astype(np.float64)
UV = read(p.attributes.TEXCOORD_0).astype(np.float64)
F = read(p.indices).reshape(-1, 3).astype(np.int64)
# Farbbild aus dem GLB
mat = g.materials[p.material]
img_i = g.textures[mat.pbrMetallicRoughness.baseColorTexture.index].source
bv = g.bufferViews[g.images[img_i].bufferView]
color = Image.open(io.BytesIO(blob[(bv.byteOffset or 0):(bv.byteOffset or 0) + bv.byteLength])).convert("RGB")
tmp = tempfile.mkdtemp()
color.save(os.path.join(tmp, "src.png"))
# Original als OBJ mit Bild (Bildkoordinaten je Ecke)
key = np.round(P / max(np.ptp(P, axis=0).max(), 1e-9) * 1e6).astype(np.int64)
_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
inv = inv.reshape(-1)
WV = P[first]; WF = inv[F]
WUV = UV[F].reshape(-1, 2)
ok = (WF[:, 0] != WF[:, 1]) & (WF[:, 1] != WF[:, 2]) & (WF[:, 0] != WF[:, 2])
WF = WF[ok]; WUV = WUV.reshape(-1, 3, 2)[ok].reshape(-1, 2)
with open(os.path.join(tmp, "src.mtl"), "w") as fo:
	fo.write("newmtl m\nmap_Kd src.png\n")
with open(os.path.join(tmp, "src.obj"), "w") as fo:
	fo.write("mtllib src.mtl\n")
	fo.write("".join("v %.7f %.7f %.7f\n" % tuple(v) for v in WV))
	fo.write("".join("vt %.7f %.7f\n" % (t[0], 1.0 - t[1]) for t in WUV))   # glTF: v nach unten, OBJ: nach oben
	fo.write("usemtl m\n")
	fo.write("".join("f %d/%d %d/%d %d/%d\n" % (f[0] + 1, 3 * i + 1, f[1] + 1, 3 * i + 2, f[2] + 1, 3 * i + 3) for i, f in enumerate(WF)))
ms = pymeshlab.MeshSet()
ms.load_new_mesh(os.path.join(tmp, "src.obj"))       # Mesh 0 = Original
ms.load_new_mesh(os.path.join(tmp, "src.obj"))       # Mesh 1 = wird verkleinert
ms.meshing_remove_wedge_tex_coords() if hasattr(ms, "meshing_remove_wedge_tex_coords") else None
ms.meshing_decimation_quadric_edge_collapse(targetfacenum=target, qualitythr=0.3, preservenormal=True, optimalplacement=True, planarquadric=True)
ms.compute_texcoord_parametrization_triangle_trivial_per_wedge(textdim=tex_size, border=3, method="Basic")
os.chdir(tmp)
ms.transfer_attributes_to_texture_per_vertex(sourcemesh=0, targetmesh=1, attributeenum="Texture Color",
		upperbound=pymeshlab.PercentageValue(float(sys.argv[5]) if len(sys.argv) > 5 else 3.0), textname="baked.png", textw=tex_size, texth=tex_size, overwrite=False, pullpush=True)
ms.set_current_mesh(1)
ms.save_current_mesh(os.path.join(tmp, "out.obj"), save_textures=True)
m = ms.mesh(1)
V = m.vertex_matrix(); FF = m.face_matrix(); W = m.wedge_tex_coord_matrix()
print("Dreiecke", len(FF))
baked = Image.open(os.path.join(tmp, "baked.png")).convert("RGB")
nP = V[FF].reshape(-1, 3)
nUV = W.reshape(-1, 2).copy()
nUV[:, 1] = 1.0 - nUV[:, 1]
faces = np.arange(len(nP)).reshape(-1, 3)
tm = trimesh.Trimesh(nP, faces, process=False)
material = trimesh.visual.material.PBRMaterial(baseColorTexture=baked, metallicFactor=0.0, roughnessFactor=1.0)
tm.visual = trimesh.visual.TextureVisuals(uv=nUV, material=material)
trimesh.Scene(tm).export(dst)
print("gespeichert", dst, os.path.getsize(dst) // 1024, "KB")
