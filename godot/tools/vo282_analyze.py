import sys, json, statistics as st, re
## vo282 step 2: joins the LUFS table (tools/vo282_lufs.sh -> /tmp/vo/lufs.tsv) with the game's file list (--vo282-dump -> /tmp/vo/dump.txt) into /tmp/vo/lines.json (per line: speaker, source, file LUFS, peak, the player's volume, level as played).
lufs = {}
for l in open('/tmp/vo/lufs.tsv'):
    f,I,P,D = l.rstrip('\n').split('\t')
    lufs[f] = (float(I) if I else None, float(P) if P else None, float(D))
rows = {}
for l in open('/tmp/vo/dump.txt'):
    if not l.startswith('[vo282] FILE'): continue
    _, id_, path, spk, vpath, insc = l.rstrip('\n').split('\t')
    p = vpath.replace('audio/','') if not path.endswith('.mp3') else path.replace('audio/','')
    rows[id_] = (spk, p)
def src(id_, spk):
    if id_.startswith(('panic_pa_', 'free_pa_')): return 'pa_panic', 1.0, 'PA'
    if id_.startswith('plaza_ad_'): return 'pa_plaza', 2.0, 'PA'
    if p.endswith('.mp3'): return 'pa_yard', 4.0, 'PA (Grudd)'
    if id_.startswith('chief_'): return 'chief', 2.0, 'crew chief'
    if id_.startswith('panic_'): return 'crowd', -2.0, 'citizens (crowd)'
    return 'snd', (2.0 if spk == 'vesk' else 0.0), spk
out = []
for id_, (spk, p) in rows.items():
    L = lufs.get(p) or lufs.get(p.replace('voice_pilot/','voice/'))
    if not L or L[0] is None: continue
    s, vol, who = src(id_, spk)
    out.append(dict(id=id_, path=p, src=s, who=who, lufs=L[0], peak=L[1], dur=L[2], vol=vol, played=L[0]+vol))
json.dump(out, open('/tmp/vo/lines.json','w'))
by = {}
for r in out: by.setdefault(r['who'], []).append(r)
print('lines', len(out))
for w, rs in sorted(by.items(), key=lambda x: -len(x[1])):
    v = sorted(r['played'] for r in rs)
    print('%-18s n=%3d min %6.1f med %6.1f max %6.1f spread %4.1f' % (w, len(v), v[0], st.median(v), v[-1], v[-1]-v[0]))
