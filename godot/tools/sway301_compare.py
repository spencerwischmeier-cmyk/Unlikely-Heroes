# sway301: per-mover before/after from two sway300 script-part TSVs (movers grouped by node path with @ids stripped)
import csv,re,sys
def load(f):
    d={}
    for r in csv.DictReader(open(f),delimiter='\t'):
        k=re.sub(r'@[A-Za-z0-9]+@\d+','@',r['path'].split(' [')[0])+' ['+(r['path'].split('[')[1].split(' @')[0] if '[' in r['path'] else '')
        pen=float(r['max_pen_m'])
        if k not in d or pen>d[k][0]: d[k]=(pen,float(r['share_through']),r['area'],r['into'].split(' [')[0][-35:],r['at'])
    return d
b=load(sys.argv[1]); a=load(sys.argv[2])
keys=sorted([k for k in set(b)|set(a) if max(b.get(k,(0,))[0],a.get(k,(0,))[0])>=0.05],key=lambda k:-b.get(k,(0,))[0])
print("| mover | area | into (before) | pen before m (share) | pen after m (share) |\n|---|---|---|---|---|")
for k in keys:
    pb=b.get(k,(0,0,'','','')); pa=a.get(k,(0,0,'','',''))
    print(f"| {k[-70:]} | {pb[2] or pa[2]} | {pb[3] or pa[3]} | {pb[0]:.2f} ({pb[1]:.2f}) | {pa[0]:.2f} ({pa[1]:.2f}) |")
