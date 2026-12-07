# Re-encode a Meshy glb's textures as baseline JPEG (optionally capped in size) without touching the mesh.
# Blender's JPEG re-export made base colours that Godot 4.7 cannot decode (model shows white).
#   python3 -I art/meshy/glb_reencode.py in.glb out.glb [max_px]
import json,struct,io,sys
from PIL import Image
src,dst=sys.argv[1],sys.argv[2]
b=open(src,'rb').read(); l=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+l])
bl=struct.unpack('<I',b[20+l:24+l])[0]; bin_=b[28+l:28+l+bl]
imgviews={im['bufferView']:im for im in j['images']}
new=bytearray(); views=[]
for k,bv in enumerate(j['bufferViews']):
    d=bin_[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']]
    if k in imgviews:
        I=Image.open(io.BytesIO(d)).convert('RGB')
        MAX=int(sys.argv[3]) if len(sys.argv)>3 else 1024
        if I.size[0]>MAX: I=I.resize((MAX,MAX),Image.LANCZOS)
        o=io.BytesIO(); I.save(o,'JPEG',quality=88); d=o.getvalue(); imgviews[k]['mimeType']='image/jpeg'
    while len(new)%4: new+=b'\0'
    bv=dict(bv); bv['byteOffset']=len(new); bv['byteLength']=len(d); new+=d; views.append(bv)
while len(new)%4: new+=b'\0'
j['bufferViews']=views; j['buffers'][0]['byteLength']=len(new)
js=json.dumps(j,separators=(',',':')).encode();
while len(js)%4: js+=b' '
out=b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(new))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(new))+b'BIN\0'+bytes(new)
open(dst,'wb').write(out); print(len(out)//1024,'KB')
