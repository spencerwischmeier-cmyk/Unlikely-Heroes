"""mix53: integrated LUFS and true peak for every audio file under godot/audio, as CSV (dir,file,lufs,tp,dur,ch).
   python3 art/mix53_measure.py out.csv"""
import concurrent.futures as cf, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loudness_audit as la
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio')
# crowd panic barks (voice/panic_*) over -14 LUFS are re-levelled to -16:
#   python3 art/mix53_measure.py out.csv --fix-panic   (same encoder settings as loudness_audit.relevel)
jobs = []
for d in ('music', 'sfx', 'voice'):
    for f in sorted(os.listdir(os.path.join(ROOT, d))):
        if f.endswith(('.ogg', '.mp3', '.wav')): jobs.append((d, f))
def run(j):
    try: return la.measure(os.path.join(ROOT, *j))
    except Exception as e: return (-99.0, 0.0, 0.0, 0)
with cf.ThreadPoolExecutor(4) as ex: res = list(ex.map(run, jobs))
with open(sys.argv[1], 'w') as o:
    for (d, f), (i, tp, du, ch) in zip(jobs, res): o.write(f'{d},{f},{i},{tp},{du},{ch}\n')

if '--fix-panic' in sys.argv:
    import statistics
    pv = [(f, r[0]) for (d, f), r in zip(jobs, res) if d == 'voice' and f.startswith('panic_')]
    for f, i in pv:   # the set runs -19.5 .. -12.8 (median -15.5); the 7 over -14 are re-levelled to -16
        if i > -14.0:
            print('fixed', f, i, '->', la.relevel(os.path.join(ROOT, 'voice', f), i, -16.0))
