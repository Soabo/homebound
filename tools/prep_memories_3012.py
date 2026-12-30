"""Christians Erinnerungsstücke (30.12.2026) herrichten – ändert nur Punkte, Normalen und Dreiecke, Texturen bleiben.
harmonica: dünne Platte in halber Höhe weg (Randpunkte an den Körper geklemmt, so bleibt er dicht) · book: hinlegen (Deckel oben, Kopf nach -z)
tractor: Schnauze nach +z.   Aufruf: python3 tools/prep_memories_3012.py EINORDNER AUSORDNER"""
import json, struct, sys, numpy as np

def run(src, dst, f):
    b = bytearray(open(src, 'rb').read()); L = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + L]); o = 28 + L
    p = j['meshes'][0]['primitives'][0]
    def off(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        return o + v.get('byteOffset', 0) + a.get('byteOffset', 0), a
    po, pa = off(p['attributes']['POSITION']); no, na = off(p['attributes']['NORMAL']); io, ia = off(p['indices'])
    P = np.frombuffer(b, '<f4', pa['count'] * 3, po).reshape(-1, 3).copy(); N = np.frombuffer(b, '<f4', pa['count'] * 3, no).reshape(-1, 3).copy()
    dt = {5125: '<u4', 5123: '<u2'}[ia['componentType']]; T = np.frombuffer(b, dt, ia['count'], io).reshape(-1, 3).copy()
    P, N, T = f(P, N, T)
    b[po:po + P.size * 4] = P.astype('<f4').tobytes(); b[no:no + N.size * 4] = N.astype('<f4').tobytes()
    t = T.astype(dt).tobytes(); b[io:io + len(t)] = t
    pa['min'] = P.min(0).tolist(); pa['max'] = P.max(0).tolist(); ia['count'] = int(T.size); ia.pop('min', None); ia.pop('max', None)
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); body = bytes(b[o:])
    open(dst, 'wb').write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(body)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(body), 0x004E4942) + body)

def rot(R): return lambda P, N, T: (P @ R.T, N @ R.T, T)
def harmonica(P, N, T):
    X, Z = 0.518, 0.2
    far = (abs(P[:, 0]) > X + 0.012) | (abs(P[:, 2]) > Z + 0.013)
    T = T[~far[T].all(1)]
    P[:, 0] = np.where(far, P[:, 0].clip(-X, X), P[:, 0]); P[:, 2] = np.where(far, P[:, 2].clip(-Z, Z), P[:, 2])
    a = P[T]; ar = np.linalg.norm(np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]), axis=1)
    T = T[ar > 1e-9]; used = np.zeros(len(P), bool); used[T] = True; P[~used] = P[T[0, 0]]
    return P, N, T
n = np.array([-0.018, 0.124, 0.992]); up = np.array([0, 0.992, -0.124]); up -= n * (up @ n); up /= np.linalg.norm(up); n /= np.linalg.norm(n)
S = np.stack([np.cross(up, n), up, n]); D = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]]).T   # Zeilen: rechts, Kopf, Deckel → x, -z, y
book = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]]).T @ S
s, d = sys.argv[1], sys.argv[2]
run(f'{s}/harmonica.glb', f'{d}/harmonica.glb', harmonica)
run(f'{s}/book.glb', f'{d}/book.glb', rot(book))
run(f'{s}/tractor.glb', f'{d}/tractor.glb', rot(np.array([[0, 0, -1.0], [0, 1, 0], [1, 0, 0]])))
