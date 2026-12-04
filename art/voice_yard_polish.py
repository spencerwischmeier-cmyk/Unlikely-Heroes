# Voices for the Relay Pylon / Hold the Gate / Container Row polish (level/yard/yard_polish.gd: the lineman's test
# phone, the storm-perch lookout, the gate punch clock, Unit Forty-Two, the suggestion box, the Row's mid-fight
# breather). Same pipeline as art/voice_plaza_polish.py: ElevenLabs eleven_v3 with audio tags in the cast voices ->
# godot/audio/voice/<id>.ogg.
#   Dodger: one take each, levelled to his other barks (about -17 LUFS, mono, vorbis q5), speech-to-text checked
#           (a take whose words drift from the line is reported, not used).
#   Vesk:   the emotion pass of art/voice_vesk.py (2 takes here, transcript check, most expressive take wins),
#           levelled to his story lines (about -19 LUFS).
# The tagged texts also go into audio/voice/script.json "yard_polish" (list rows), so the HUD subtitles them with
# the tags stripped. Lines whose .ogg is missing still play as subtitles (junk_opening.gd say()).
#   python3 art/voice_yard_polish.py             # everything not recorded yet (takes are cached in TMP)
#   python3 art/voice_yard_polish.py yp_phone_1  # just these ids
import json, os, sys, difflib, concurrent.futures as cf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_vesk as V
import voice_junk_opening as J

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = os.environ.get('YARD_TMP', '/tmp/claude-0/el/yard_polish')
J.TMP = TMP

# id, speaker, tagged line (the subtitle is the line without its [tags]; keep it word for word with the code's text)
LINES = [
 ["yp_phone_1", "dodger", "[listening in, delighted] Crossed line! Someone in the yard just ordered forty pizzas. [giggles] Extra bolts."],
 ["yp_phone_2", "vesk", "[dry] Put it on Grudd's tab."],
 ["yp_perch_1", "dodger", "[uneasy] Vesk? That big crane over the yard. [nervous] Was it pointing at us before?"],
 ["yp_perch_2", "vesk", "[dismissive] It's a crane. It points at everything."],
 ["yp_clock_1", "dodger", "[reading, gleeful] Clocked in: Vesk. Job: intruder. Overtime: yes!"],
 ["yp_clock_2", "vesk", "[grumbling] Pays better than the junkyard."],
 ["yp_unit_1", "dodger", "[whispering] It's Unit Forty-Two! In the quench tank. On his break."],
 ["yp_unit_2", "vesk", "[low, conspiratorial] We never saw you."],
 ["yp_box_1", "dodger", "[reading, amused] Suggestions: more breaks. Fewer cranes. [deadpan] Please send help."],
 ["yp_row_half", "dodger", "[breathless, urgent] Half of them down! Here, a repair cell. More coming!"],
]

def level(lid, target):
    """re-level an ogg in place to `target` LUFS (peak at most -1.3 dBFS), as the other cast lines sit"""
    import subprocess
    src = f'{OUT}/{lid}.ogg'; tmp = f'{TMP}/{lid}.lvl.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, tmp], check=True)
    st = subprocess.run(['ffmpeg', '-i', tmp, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', tmp, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(target - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-af', f'volume={gain:.2f}dB', '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', src], check=True)
    return f'in={li:.1f} gain={gain:.1f}'

def update_script():
    p = f'{OUT}/script.json'
    txt = open(p, encoding='utf-8').read()
    d = json.loads(txt)
    if 'yard_polish' in d:
        s = txt.index('"yard_polish": [')
        e = txt.index('\n]', s) + 2
        txt = txt[:s].rstrip().rstrip(',') + txt[e:]
    rows = ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in LINES)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"yard_polish": [\n' + rows + '\n]\n}\n'
    open(p, 'w', encoding='utf-8').write(txt)
    json.load(open(p, encoding='utf-8'))   # still valid

if __name__ == '__main__':
    want = set(sys.argv[1:])
    sel = lambda lid: (lid in want) if want else not os.path.exists(f'{OUT}/{lid}.ogg')
    dl = {r[0]: r[2] for r in LINES if r[1] == 'dodger' and sel(r[0])}
    vl = {r[0]: r[2] for r in LINES if r[1] == 'vesk' and sel(r[0])}
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(J.dodger_take, k, v) for k, v in dl.items()]):
            try:
                lid, info = f.result()
                heard = V.stt(f'{TMP}/{lid}.mp3')
                match = difflib.SequenceMatcher(None, V.words(V.strip(dl[lid])), V.words(heard)).ratio()
                flag = '' if match >= 0.8 else '  <-- CHECK (transcript drifts)'
                if match < 0.8: os.remove(f'{OUT}/{lid}.ogg')
                print(f'{lid:16s} {info} match {match:.2f} | {heard}{flag}', flush=True)
            except Exception as e: print('ERR', e, flush=True)
    if vl:
        V.LINES = vl; V.TMP = TMP + '/vesk'; V.TAKES = 2
        res = {}
        with cf.ThreadPoolExecutor(4) as ex:
            futs = {ex.submit(V.take, lid, k): (lid, k) for lid in vl for k in range(V.TAKES)}
            for f in cf.as_completed(futs):
                lid, k = futs[f]
                try: res.setdefault(lid, []).append(f.result())
                except Exception as e: print('ERR', lid, k, e, flush=True)
        for lid in vl:
            if lid not in res: continue
            best = V.pick(lid, res[lid])
            V.to_ogg(best['mp3'], lid)
            lv = level(lid, -18.8)   # Vesk's story lines sit about -19 LUFS (dock_intro_2, junk_reveal_2)
            print(f"{lid:16s} {lv} take {best['mp3'][-5]} match {best['match']:.2f} score {best['score']:.2f} | {best['heard']}", flush=True)
    print('chars sent:', sum(len(t) for t in dl.values()) + sum(len(t) for t in vl.values()) * 2)
    update_script()
