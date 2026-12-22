#!/usr/bin/env python3
"""tell259_view.py <dir>... : scores the stills of --tell259-view (tell259_view.gd), one line per shot, then the medians per attack.
px     pixels the tell fills when nothing is in front of it (720p)
shown  share of them that change when the tell is hidden (the rest is covered, or the same colour as what is behind)
gap    median colour difference (Lab dE) between the shown tell and what is behind it"""
import sys,json,os,statistics as S,collections
import numpy as np
from PIL import Image
def lab(p):
    a=np.asarray(Image.open(p).convert('RGB'))/255.
    a=np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
    x=a@np.array([[.4124,.2126,.0193],[.3576,.7152,.1192],[.1805,.0722,.9505]])/np.array([.9505,1,1.089])
    f=np.where(x>.008856,np.cbrt(x),7.787*x+16/116)
    return np.stack([116*f[...,1]-16,500*(f[...,0]-f[...,1]),200*(f[...,1]-f[...,2])],-1)
de=lambda a,b:np.linalg.norm(a-b,axis=-1)
for d in sys.argv[1:]:
    T=collections.defaultdict(list)
    for l in open(d+'/shots.jsonl'):
        r=json.loads(l); s='%s/%02d_'%(d,r['n'])
        if not os.path.exists(s+'d.png'): continue
        a,t,u,b=[lab(s+c+'.png') for c in 'atud']
        m=de(u,b)>3; px=int(m.sum()); df=de(a,t); v=m&(df>3)
        sh=v.sum()/px if px else 0; gap=float(np.median(df[v])) if v.sum()>5 else 0
        T[r['key']].append((px,sh,gap)); print('%s %02d %-20s %4.0f m  px %6d  shown %.2f  gap %5.1f'%(d,r['n'],r['key'],r['dist'],px,sh,gap))
    for k,v in sorted(T.items()): print('%s MEDIAN %-20s n %d  px %6d  shown %.2f  gap %5.1f'%(d,k,len(v),*[S.median(x[i] for x in v) for i in range(3)]))
