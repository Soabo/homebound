"""Christians Erinnerungsstücke vom 31.12.2026: Stein leicht drehen (freie Seite für „PAPA“ nach vorn, Marienkäfer rechts vorn) und die Stellen der
vier Buchstaben auf der Oberfläche ausrechnen; Murmel: Weiß der Textur → Glas (marble_glass.png). Aufruf: python3 … EINORDNER AUSORDNER"""
import io, json, struct, sys, numpy as np
from PIL import Image
sys.argv, args = [sys.argv[0], '/dev/null', '/dev/null'], sys.argv[1:]
src, dst = args
code = open(__file__.replace('3112', '3012')).read().split("def harmonica")[0]
exec(code)   # run() und rot() aus dem ersten Satz
W = 0.105                                   # Breite des Steins in Metern
t = np.radians(-10.0); R = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
keep = {}
def stone(P, N, T):
    P2, N2 = P @ R.T, N @ R.T; s = W / np.ptp(P2[:, 0]); c = (P2.max(0) + P2.min(0)) / 2; tri = P[T]
    keep['length'] = round(float(np.ptp(P2[:, 2]) * s), 4); keep['letters'] = []
    for x, y in ((-.46, .0), (-.2, .03), (.05, .0), (.3, .04)):
        A, B, D = (tri[:, k, :2] for k in range(3)); q = np.array([x, y])
        d = (B - A)[:, 0] * (D - A)[:, 1] - (B - A)[:, 1] * (D - A)[:, 0]; d[abs(d) < 1e-12] = 1e-12
        u = ((q - A)[:, 0] * (D - A)[:, 1] - (q - A)[:, 1] * (D - A)[:, 0]) / d; v = ((B - A)[:, 0] * (q - A)[:, 1] - (B - A)[:, 1] * (q - A)[:, 0]) / d
        k = np.where((u >= 0) & (v >= 0) & (u + v <= 1))[0]; z = tri[k, 0, 2] * (1 - u[k] - v[k]) + tri[k, 1, 2] * u[k] + tri[k, 2, 2] * v[k]; z = z.max()
        near = np.linalg.norm(P - [x, y, z], axis=1) < 0.13; n = N[near].mean(0) @ R.T; n /= np.linalg.norm(n)
        p = (R @ [x, y, z] - [c[0], P2[:, 1].min(), c[2]]) * s
        keep['letters'].append((np.round(p, 4).tolist(), np.round(n, 3).tolist()))
    return P2, N2, T
run(f'{src}/stone.glb', f'{dst}/stone.glb', stone); print(keep)
b = open(f'{src}/marble.glb', 'rb').read(); L = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + L]); o = 28 + L
i = j['images'][j['textures'][j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]; v = j['bufferViews'][i['bufferView']]
im = np.asarray(Image.open(io.BytesIO(b[o + v.get('byteOffset', 0):][:v['byteLength']])).convert('RGB').resize((1024, 1024), Image.LANCZOS)).astype(float)
a = np.clip((im.max(2) - im.min(2) - 14) / 70, 0, 1); w = (1 - a)[..., None]
Image.fromarray(np.dstack([im * (1 - w) + (im * .35 + np.array([205, 228, 232.]) * .65) * w, (.2 + .76 * a) * 255]).clip(0, 255).astype('uint8')).save(f'{dst}/marble_glass.png')
