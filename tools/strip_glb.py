"""Wirft aus einem geriggten GLB weg, was das Spiel nicht braucht: Bewegungen außer den genannten, Bilder und Materialien (--no-tex).
Aufruf: python3 tools/strip_glb.py QUELLE ZIEL "Idle,Walk,…" [--no-tex]"""
import json, struct, sys

src, dst, keep = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
b = open(src, "rb").read()
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n])
blob = b[20 + n + 8:]
j["animations"] = [a for a in j.get("animations", []) if a.get("name") in keep]
missing = set(keep) - {a["name"] for a in j["animations"]}
if missing:
    sys.exit("fehlt: %s" % missing)
if "--no-tex" in sys.argv:
    for k in ("images", "textures", "samplers", "materials"):
        j.pop(k, None)
    for m in j["meshes"]:
        for p in m["primitives"]:
            p.pop("material", None)
            for a in [a for a in p["attributes"] if a.startswith("TEXCOORD")]:
                p["attributes"].pop(a)
acc = set()
for m in j["meshes"]:
    for p in m["primitives"]:
        acc |= set(p["attributes"].values()) | {p["indices"]}
for s in j.get("skins", []):
    acc.add(s["inverseBindMatrices"])
for a in j["animations"]:
    for s in a["samplers"]:
        acc |= {s["input"], s["output"]}
amap = {o: i for i, o in enumerate(sorted(acc))}
j["accessors"] = [j["accessors"][o] for o in sorted(acc)]
for m in j["meshes"]:
    for p in m["primitives"]:
        p["attributes"] = {k: amap[v] for k, v in p["attributes"].items()}
        p["indices"] = amap[p["indices"]]
for s in j.get("skins", []):
    s["inverseBindMatrices"] = amap[s["inverseBindMatrices"]]
for a in j["animations"]:
    for s in a["samplers"]:
        s["input"], s["output"] = amap[s["input"]], amap[s["output"]]
used = sorted({a["bufferView"] for a in j["accessors"]} | {i["bufferView"] for i in j.get("images", [])})
out, views, vmap = bytearray(), [], {}
for o in used:
    v = dict(j["bufferViews"][o])
    off = v.get("byteOffset", 0)
    out += b"\0" * (-len(out) % 4)
    v["byteOffset"] = len(out)
    out += blob[off:off + v["byteLength"]]
    vmap[o] = len(views)
    views.append(v)
for a in j["accessors"]:
    a["bufferView"] = vmap[a["bufferView"]]
for i in j.get("images", []):
    i["bufferView"] = vmap[i["bufferView"]]
j["bufferViews"] = views
out += b"\0" * (-len(out) % 4)
j["buffers"] = [{"byteLength": len(out)}]
t = json.dumps(j, separators=(",", ":")).encode()
t += b" " * (-len(t) % 4)
open(dst, "wb").write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(t) + 8 + len(out)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(out), 0x004E4942) + bytes(out))
print(dst, len(out) // 1024, "KB")
