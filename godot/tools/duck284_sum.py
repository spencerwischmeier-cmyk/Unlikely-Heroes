import sys, statistics as st
for f in sys.argv[1:]:
    R=[l.rstrip('\n').split('\t') for l in open(f) if l.startswith('[duck284] LINE')]
    for cls in ('fight','calm'):
        r=[x for x in R if x[3]==cls and x[2] in ('dodger','vesk')]
        if not r: continue
        mg=[float(x[9]) for x in r]; p10=[float(x[10]) for x in r]; mk=[float(x[11]) for x in r]; md=[float(x[12]) for x in r]
        bur=sum(1 for x in mg if x<3)
        print('%-8s %-5s n=%3d margin med %+5.1f min %+5.1f | p10 med %+5.1f | masked mean %4.0f%% | lines margin<3dB %d | music dip mean %.1f' % (f.split('/')[-1],cls,len(r),st.median(mg),min(mg),st.median(p10),100*st.mean(mk),bur,st.mean(md)))
