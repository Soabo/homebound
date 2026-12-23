"""Verkleinert die eingebetteten Bilder eines GLB (Farbe/Rauheit) und legt sie als JPG ab (Christian 23.12.2026: Gastromodelle, viele kleine Dinge).
Aufruf: python3 -I tools/shrink_textures.py EIN.glb AUS.glb KANTE"""
import sys, io
from pygltflib import GLTF2, BufferView
from PIL import Image
src, dst, edge = sys.argv[1], sys.argv[2], int(sys.argv[3])
g = GLTF2().load(src); blob = g.binary_blob(); 
# nur behalten, was das Netz wirklich benutzt (decimate_static lässt die alte, große Geometrie in der Datei)
used = []
for m in g.meshes:
    for p in m.primitives:
        for k, a in list(vars(p.attributes).items()):
            if isinstance(a, int) and a not in used: used.append(a)
        if p.indices is not None and p.indices not in used: used.append(p.indices)
amap = {a: i for i, a in enumerate(used)}
for m in g.meshes:
    for p in m.primitives:
        for k, a in list(vars(p.attributes).items()):
            if isinstance(a, int): setattr(p.attributes, k, amap[a])
        if p.indices is not None: p.indices = amap[p.indices]
g.accessors = [g.accessors[a] for a in used]
views = []
for a in g.accessors:
    if a.bufferView not in views: views.append(a.bufferView)
for im in g.images:
    if im.bufferView not in views: views.append(im.bufferView)
vmap = {v: i for i, v in enumerate(views)}
for a in g.accessors: a.bufferView = vmap[a.bufferView]
for im in g.images: im.bufferView = vmap[im.bufferView]
g.bufferViews = [g.bufferViews[v] for v in views]
img_views = {im.bufferView: im for im in g.images}
out = bytearray()
for i, v in enumerate(g.bufferViews):
    data = blob[(v.byteOffset or 0):(v.byteOffset or 0) + v.byteLength]
    if i in img_views:
        im = Image.open(io.BytesIO(data)).convert("RGB")
        if max(im.size) > edge: im = im.resize((edge, edge), Image.LANCZOS)
        b = io.BytesIO(); im.save(b, "JPEG", quality=90); data = b.getvalue(); img_views[i].mimeType = "image/jpeg"
    while len(out) % 4: out.append(0)
    v.byteOffset, v.byteLength = len(out), len(data); out += data
while len(out) % 4: out.append(0)
g.buffers[0].byteLength = len(out); g.set_binary_blob(bytes(out)); g.save(dst)
print(dst, len(out) // 1024, "KB")
