# Christians Bärenfalle (01.01.2027): schneidet die beiden Bügel heraus, damit sie zuschnappen können.
# Ergebnis: drei Netze „Base“, „JawA“ (z > 0), „JawB“ (z < 0); die Bügel drehen sich um die x-Achse auf Höhe der Bolzen.
# Aufruf: python3 tools/split_bear_trap.py VERKLEINERT.glb ZIEL.glb
import sys, io, struct, json, numpy as np
from PIL import Image
d = open(sys.argv[1], 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); blob = d[28 + n:]
HINGE_Y = 0.02
def acc(i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    t = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    o = bv.get('byteOffset', 0) + a.get('byteOffset', 0); st = bv.get('byteStride') or np.dtype(t).itemsize * k
    raw = np.frombuffer(blob, np.uint8, count=st * (a['count'] - 1) + np.dtype(t).itemsize * k, offset=o)
    return np.lib.stride_tricks.as_strided(raw, (a['count'], np.dtype(t).itemsize * k), (st, 1)).copy().view(t).reshape(a['count'], k)
p = j['meshes'][0]['primitives'][0]
A = {k: acc(v) for k, v in p['attributes'].items()}; F = acc(p['indices']).reshape(-1, 3).astype(int); P = A['POSITION']
c = P[F].mean(1)
r = np.hypot(c[:, 0], c[:, 2])
front = (c[:, 2] > 0.12) & (r > 0.41) & (r < 0.535)      # außerhalb liegt die Kette
back = (c[:, 2] < -0.12) & (r > 0.45)                    # weiter innen liegt der Haltehaken
ring = front | back
parts = [('Base', ~ring), ('JawA', ring & (c[:, 2] > 0)), ('JawB', ring & (c[:, 2] < 0))]
out = bytearray(); views = []; accs = []
def add(a, ty, target):
    while len(out) % 4: out.append(0)
    views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': a.nbytes, 'target': target}); out.extend(a.tobytes())
    r = {'bufferView': len(views) - 1, 'componentType': 5126 if a.dtype == np.float32 else 5125, 'count': len(a), 'type': ty}
    if ty == 'VEC3': r['min'] = a.min(0).tolist(); r['max'] = a.max(0).tolist()
    accs.append(r); return len(accs) - 1
meshes = []; nodes = []
for name, m in parts:
    f = F[m]; u, inv = np.unique(f, return_inverse=True); off = np.array([0, HINGE_Y if name != 'Base' else 0, 0], np.float32)
    at = {}
    for k, a in A.items():
        v = a[u].astype(np.float32)
        if k == 'POSITION': v = v - off
        at[k] = add(v, {2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}[v.shape[1]], 34962)
    meshes.append({'name': name, 'primitives': [{'attributes': at, 'indices': add(inv.reshape(-1).astype(np.uint32), 'SCALAR', 34963), 'material': 0}]})
    nodes.append({'name': name, 'mesh': len(meshes) - 1, 'translation': [float(x) for x in off]}); print(name, len(f))
imgs = []
for im in j['images']:
    bv = j['bufferViews'][im['bufferView']]; o = bv.get('byteOffset', 0); pic = Image.open(io.BytesIO(blob[o:o + bv['byteLength']])).convert('RGB')
    if max(pic.size) > 1024: pic = pic.resize((1024, 1024), Image.LANCZOS)
    b = io.BytesIO(); pic.save(b, 'JPEG', quality=90); b = b.getvalue()
    while len(out) % 4: out.append(0)
    views.append({'buffer': 0, 'byteOffset': len(out), 'byteLength': len(b)}); out.extend(b); imgs.append({'bufferView': len(views) - 1, 'mimeType': 'image/jpeg'})
while len(out) % 4: out.append(0)
g = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0, 1, 2]}], 'nodes': nodes, 'meshes': meshes, 'accessors': accs, 'bufferViews': views,
     'buffers': [{'byteLength': len(out)}], 'images': imgs, 'materials': j['materials'], 'textures': j['textures'], 'samplers': j.get('samplers', [])}
if not g['samplers']: del g['samplers']
js = json.dumps(g).encode(); js += b' ' * (-len(js) % 4)
open(sys.argv[2], 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(out)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(out), b'BIN\0') + bytes(out))
