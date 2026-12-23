# python3 bake.py <log of a run with --g995-bake>: writes dice.gd, the number each prop starts from
import re,sys,os
r=re.findall(r'\[g995\] (\d+) (-?\d+)',open(sys.argv[1]).read()); assert len(dict(r))==len(r),'two props share a name'
o=['extends RefCounted','## g995: hash of a prop\'s name -> where its dice stand. Written by bake.py, not by hand.','const AT := {']
for i in range(0,len(r),4): o.append('\t'+' '.join('%s: %s,'%x for x in r[i:i+4]))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'dice.gd'),'w').write('\n'.join(o+['}'])+'\n'); print(len(r))
