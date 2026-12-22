# reads g630_bench.gd's frames: python3 g630_score.py <dir without> <dir with> ... (needs numpy, scipy)
import sys,glob,os,numpy as np
from collections import defaultdict
from scipy import ndimage as nd
W,H=320,180; DX,DY=.25,.07
def load(d):
    r=defaultdict(list)
    for f in sorted(glob.glob(d+"/*.bin")):
        a=np.fromfile(f,np.uint8).reshape(2,H,W,3).astype(np.float32); r[os.path.basename(f)[:-7]].append(a)
    return {k:np.stack(v) for k,v in r.items()}
def warp(a,sx,sy): return nd.shift(a,(sy,sx),order=3,mode='nearest')
def flick(A,s):  # A: t,H,W ; difference left once the pan is taken out, softened as the eye does
    o=[]
    for t in range(len(A)-1): o.append(np.abs(nd.uniform_filter(warp(A[t+1],s[0],s[1])-A[t],2))[4:-4,4:-4])
    return np.stack(o)
def sign(T):
    return min(((sx*DX,sy*DY) for sx in (1,-1) for sy in (1,-1)),key=lambda s:np.abs(warp(T[1],*s)-T[0]).mean())
def score(v):
    g=v.mean(4); T=g[:,1]; A=g[:,0]; s=sign(T)
    m=(nd.maximum_filter(np.abs(T[0]-nd.median_filter(T[0],15)),3)>8)[4:-4,4:-4]
    fa=flick(A,s); return fa[:,m].mean(), (fa.max(0)>8)[m].mean()*100, np.abs(nd.uniform_filter(A[0]-T[0],3))[4:-4,4:-4][m].mean(), (A[0]-T[0])[4:-4,4:-4][m].mean()
def steady(v):  # the same spot on the prop followed through the pan: how much it varies as a share of its contrast (needs 12+ frames)
    g=v.mean(4); T=g[:,1]; A=g[:,0]; s=sign(T)
    a,t=[np.stack([nd.uniform_filter(warp(X[i],s[0]*i,s[1]*i),2) for i in range(len(X))])[:,8:-8,12:-12] for X in (A,T)]
    bg=nd.median_filter(t.mean(0),15); m=nd.maximum_filter(np.abs(t.mean(0)-bg),3)>8
    return a.std(0)[m].mean()/max(np.abs(a.mean(0)-bg)[m].mean(),1)*100
if __name__ == "__main__":
    ds=[(d,load(d)) for d in sys.argv[1:]]
    keys=sorted(set().union(*[r.keys() for _,r in ds]))
    for k in keys:
        print(k); 
        for d,r in ds:
            if k in r and len(r[k])>3: print("   %-26s flicker %5.2f  bad %5.1f%%  off %5.2f  brighter %+5.2f  uneven %5.2f%%"%((d.split('/')[-1],)+score(r[k])+(steady(r[k]),)))
