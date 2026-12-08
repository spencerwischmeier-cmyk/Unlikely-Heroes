# Step 1 of removing the painted brows: rasterises the brow area (front ortho screen ellipses) into a UV mask -> /tmp/nh/browmask.npy.
import bpy, numpy as np, math, json, sys
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='/home/user/unlikely-heroes/godot/models/hero_dome.glb')
for a in bpy.data.objects:
    if a.type=='ARMATURE': a.data.pose_position='REST'
m=[o for o in bpy.data.objects if o.type=='MESH'][0]
bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get(); me=m.evaluated_get(dg).to_mesh()
mw=m.matrix_world
def scr(p): return ((p.x/0.4)*800+400, (1.42-p.z)/0.4*800+400)
# masks in screen px: ellipses (cx,cy,rx,ry)
brows=[(222,338,165,100),(580,338,165,100)]
uvl=me.uv_layers.active.data
im=[i for i in bpy.data.images if i.name=='Image_0'][0]; W,H=im.size
mask=np.zeros((H,W),np.uint8)
me.calc_loop_triangles()
def inm(sx,sy):
    for cx,cy,rx,ry in brows:
        if ((sx-cx)/rx)**2+((sy-cy)/ry)**2<1: return True
    return False
cnt=0
for t in me.loop_triangles:
    ps=[mw@me.vertices[v].co for v in t.vertices]
    if min(p.y for p in ps)>-0.15 or max(p.z for p in ps)<1.3: continue
    n=(mw.to_3x3()@t.normal); 
    if n.y>0.1: continue
    ss=[scr(p) for p in ps]
    if not any(inm(*s) for s in ss) and not inm(sum(s[0] for s in ss)/3,sum(s[1] for s in ss)/3): continue
    uv=[uvl[li].uv for li in t.loops]
    U=np.array([[u.x*W,(1-u.y)*H] for u in uv])
    x0,y0=np.floor(U.min(0)).astype(int); x1,y1=np.ceil(U.max(0)).astype(int)
    xs,ys=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); P=np.stack([xs.ravel()+0.5,ys.ravel()+0.5],1)
    a,b,c=U; v0=b-a; v1=c-a; v2=P-a
    d00=v0@v0; d01=v0@v1; d11=v1@v1; den=d00*d11-d01*d01
    if abs(den)<1e-9: continue
    d20=v2@v0; d21=v2@v1; wv=(d11*d20-d01*d21)/den; ww=(d00*d21-d01*d20)/den; wu=1-wv-ww
    inside=(wu>=-0.02)&(wv>=-0.02)&(ww>=-0.02)
    S=np.array(ss)
    sp=wu[:,None]*S[0]+wv[:,None]*S[1]+ww[:,None]*S[2]
    for (px,py),(sx,sy),ok in zip(P.astype(int),sp,inside):
        if ok and 0<=px<W and 0<=py<H: mask[py,px]=255; cnt+=1
print('mask px',cnt)
np.save('/tmp/nh/browmask.npy',mask)
# raycast depths
bvh_obj=m.evaluated_get(dg)
inv=mw.inverted()
res={}
for name,(sx,sy) in {'eye_r_screen_left':(245,485),'eye_l_screen_right':(545,485),'brow_sl':(220,340),'brow_sr':(582,340),'snout':(400,520)}.items():
    x=(sx-400)/800*0.4; z=1.42-(sy-400)/800*0.4
    o=inv@Vector((x,-2,z)); d=(inv.to_3x3()@Vector((0,1,0))).normalized()
    hit,loc,nor,idx=bvh_obj.ray_cast(o,d)
    res[name]=list((mw@loc)) if hit else None
print(json.dumps(res))
