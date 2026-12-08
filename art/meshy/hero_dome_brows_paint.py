# Paints the pilot's painted brows out of hero_dome.glb's base colour (step 2; mask from hero_dome_brows_mask.py, pip bpy).
# Run: python3 -I hero_dome_brows_paint.py <glb with brows> <out glb>   (reads /tmp/nh/browmask.npy). Order: build_hero_dome.py -> glb_reencode.py 2048 -> hero_dome_brows_mask.py -> this; then delete godot/models/hero_dome_Image_* and reimport.
import json,struct,io,sys,numpy as np,cv2
from PIL import Image
src=sys.argv[1]; dst=sys.argv[2]
b=open(src,'rb').read(); l=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+l])
bl=struct.unpack('<I',b[20+l:24+l])[0]; bin_=b[28+l:28+l+bl]
mat=j['materials'][0]; ti=mat['pbrMetallicRoughness']['baseColorTexture']['index']; ii=j['textures'][ti]['source']
bvi=j['images'][ii]['bufferView']; print('img',ii,j['images'][ii].get('name'))
mask=np.load('/tmp/nh/browmask.npy')
new=bytearray(); views=[]
for k,bv in enumerate(j['bufferViews']):
    d=bin_[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']]
    if k==bvi:
        I=np.array(Image.open(io.BytesIO(d)).convert('RGB'))
        mk=cv2.resize(mask,(I.shape[1],I.shape[0]),interpolation=cv2.INTER_NEAREST)
        mk=cv2.dilate(mk,np.ones((5,5),np.uint8))
        sel=mk>0
        lum=I.mean(2)
        fur=I[sel&(lum<150)]
        base=np.median(fur,0) if len(fur) else np.array([95,110,125])
        print('fur',base)
        # replace bright (painted brow) texels and soften the rest of the patch towards fur
        rng=np.random.default_rng(1)
        grain=cv2.GaussianBlur(rng.normal(0,9,I.shape[:2]).astype(np.float32),(0,0),1.0)
        furimg=np.clip(base[None,None,:]+grain[...,None]*np.array([0.9,1.0,1.1]),0,255)
        w=np.clip((lum-110)/50.0,0,1)*sel
        w=cv2.GaussianBlur(w.astype(np.float32),(0,0),1.5)
        o2=(I*(1-w[...,None])+furimg*w[...,None]).astype(np.uint8)
        Image.fromarray(o2).save('/tmp/nh/tex_after.png'); Image.fromarray(I).save('/tmp/nh/tex_before.png')
        o=io.BytesIO(); Image.fromarray(o2).save(o,'JPEG',quality=90); d=o.getvalue(); j['images'][ii]['mimeType']='image/jpeg'
    while len(new)%4: new+=b'\0'
    bv=dict(bv); bv['byteOffset']=len(new); bv['byteLength']=len(d); new+=d; views.append(bv)
while len(new)%4: new+=b'\0'
j['bufferViews']=views; j['buffers'][0]['byteLength']=len(new)
js=json.dumps(j,separators=(',',':')).encode()
while len(js)%4: js+=b' '
open(dst,'wb').write(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(new))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(new))+b'BIN\0'+bytes(new))
