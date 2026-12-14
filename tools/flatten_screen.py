# Macht die gewölbte Bildröhre eines Monitor-Modells flach (Christian 14.12.: Bild passt sonst nicht drauf).
# Alle Punkte im Rechteck |x| < HALB_X, Y_UNTEN < y < Y_OBEN, die vor der Ebene z = Z_OBEN + (Y_OBEN - y) * NEIGUNG
# liegen, werden auf diese Ebene geschoben. Datei-Einheiten, Front = +z.
# Aufruf: python3 tools/flatten_screen.py QUELLE ZIEL HALB_X Y_UNTEN Y_OBEN Z_OBEN NEIGUNG
import pygltflib, numpy as np, sys
src, dst = sys.argv[1], sys.argv[2]
hx, y0, y1, z1, slope = map(float, sys.argv[3:8])
g = pygltflib.GLTF2().load(src); blob = bytearray(g.binary_blob())
p = g.meshes[0].primitives[0]
a = g.accessors[p.attributes.POSITION]; bv = g.bufferViews[a.bufferView]
off = (bv.byteOffset or 0) + (a.byteOffset or 0)
stride = bv.byteStride or 12
raw = np.frombuffer(blob, np.uint8)
P = np.stack([raw[off + i * stride: off + i * stride + 12].view(np.float32) for i in range(a.count)]).copy()
zp = z1 + (y1 - P[:, 1]) * slope
sel = (np.abs(P[:, 0]) < hx) & (P[:, 1] > y0) & (P[:, 1] < y1) & (P[:, 2] > zp)
P[sel, 2] = zp[sel]
for i in np.nonzero(sel)[0]:
    blob[off + i * stride: off + i * stride + 12] = P[i].astype(np.float32).tobytes()
a.min = P.min(0).tolist(); a.max = P.max(0).tolist()
print("Punkte flach gemacht:", int(sel.sum()))
g.set_binary_blob(bytes(blob)); g.save(dst)
