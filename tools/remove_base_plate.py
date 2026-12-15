# Entfernt eine mitgebackene Bodenplatte (alle Dreiecke ganz unterhalb Y_CUT) aus einem GLB mit einem Mesh.
# Aufruf: python3 tools/remove_base_plate.py QUELLE ZIEL Y_CUT [RADIUS]   (Y_CUT in Datei-Einheiten, z. B. -0.228 beim Funkgerät)
# Mit RADIUS fallen nur Dreiecke weg, die unter Y_CUT liegen UND eine Ecke weiter als RADIUS von der Mitte (x/z) haben –
# so bleibt der eigene Boden des Gegenstands (Weckglas 15.12.: Platte r bis 1,4, Glas r 0,16).
import pygltflib,numpy as np,sys
src,dst,ycut=sys.argv[1],sys.argv[2],float(sys.argv[3])
rad=float(sys.argv[4]) if len(sys.argv)>4 else -1.0
g=pygltflib.GLTF2().load(src); blob=bytearray(g.binary_blob())
def acc(i):
    a=g.accessors[i]; bv=g.bufferViews[a.bufferView]
    n={5126:np.float32,5125:np.uint32,5123:np.uint16}[a.componentType]
    k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a.type]
    off=(bv.byteOffset or 0)+(a.byteOffset or 0)
    return np.frombuffer(bytes(blob),n,a.count*k,off).reshape(a.count,k) if k>1 else np.frombuffer(bytes(blob),n,a.count,off), a, bv
p=g.meshes[0].primitives[0]
P,_,_=acc(p.attributes.POSITION)
I,ia,ibv=acc(p.indices); T=I.reshape(-1,3)
keep=P[T][:,:,1].max(1)>ycut      # Dreieck bleibt, wenn eine Ecke über der Platte liegt
if rad>0:
    R=np.hypot(P[T][:,:,0],P[T][:,:,2]).max(1)
    keep=keep|(R<=rad)
T2=T[keep].astype(I.dtype).ravel()
print('Dreiecke',len(T),'->',keep.sum())
off=(ibv.byteOffset or 0)+(ia.byteOffset or 0)
blob[off:off+T2.nbytes]=T2.tobytes(); ia.count=int(T2.size)
used=np.unique(T2); pa=g.accessors[p.attributes.POSITION]
pa.min=P[used].min(0).tolist(); pa.max=P[used].max(0).tolist()
g.set_binary_blob(bytes(blob)); g.save(dst)
