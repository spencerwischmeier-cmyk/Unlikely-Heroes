# sway300: picks the real pass-through cases from the probe's shader TSVs and writes the zone table for sway300.gd.
# usage: python3 sway300_zones.py before.tsv [after1.tsv ...] > zones.txt
# The first TSV (fix off) places a zone at every spot a swaying piece went into still scenery; each later TSV (fix on)
# adds zones for new spots and halves k where a zone's spot is still crossed.
import csv,sys,re
PLANT=re.compile(r'MM_|LeafClumps|Clumps_|Grass|grass|leafy|petal|flower',re.I)
PLANTMESH=re.compile(r'ArrayMesh \(0\.7, 0\.2, 0\.7\)|SphereMesh \(1\.7, 2\.0, 2\.0\)|ArrayMesh \(1\.8, 0\.3, 1\.9\)')
def isplant_target(into):
    p=into.split(' [')[0]
    return bool(PLANT.search(p)) or ('MultiMeshInstance3D' in p and PLANTMESH.search(into) is not None)
def rows_of(f):
    rows=list(csv.DictReader(open(f),delimiter='\t'))
    movers=set(r['path'].split(' [')[0].split('#')[0] for r in rows)
    sel=[]
    for r in rows:
        pen=float(r['max_pen_m']); sh=float(r['share_through']); sw=float(r['max_sway_m'])
        if pen<0.04 or sh<0.02 or not r['at']: continue
        plantp=r['family'] in('leaf_clump','grass_tuft','garden_foliage') or bool(PLANT.search(r['path'].split(' [')[0]))
        if plantp and isplant_target(r['into']): continue
        if r['into'].split(' [')[0] in movers: continue   # the obstacle sways too (a lamp's own shade, cloth on cloth)
        at=tuple(float(v) for v in r['at'].split(','))
        sel.append((r['family'],at,sw,pen,r['path'].split(' [')[0],r['into'].split(' [')[0]))
    sel.sort(key=lambda s:-s[3])
    return sel
zones=[]
for n,f in enumerate(sys.argv[1:]):
    hit=set()
    for fam,at,sw,pen,path,into in rows_of(f):
        k=max(0.2,(sw-pen-0.03)/sw)
        for i,z in enumerate(zones):
            if z[0]==fam and sum((a-b)**2 for a,b in zip(z[1],at))<0.6**2:
                if n>0 and z[8]<n and i not in hit: z[4]=max(0.05,z[4]*0.5); hit.add(i)   # still crossed with the fix on
                elif n==0: z[3]=max(z[3],pen); z[2]=max(z[2],sw); z[4]=min(z[4],k)
                z[5]+=1; break
        else: zones.append([fam,at,sw,pen,k,1,path,into,n])
print(len(zones),'zones',file=sys.stderr)
for z in zones:
    print('\t["%s", Vector3(%.2f, %.2f, %.2f), %.2f, %.2f],   # pen %.2f (round %d) %s -> %s'%(z[0],*z[1],z[2]+0.1,z[4],z[3],z[8],z[6][:50],z[7][-40:]))
