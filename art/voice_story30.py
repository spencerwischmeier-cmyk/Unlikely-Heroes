# Voices for the story30 beats (systems/story_beats.gd, level/areas/y_story30.gd, cutscene/scene_haul.gd): the
# work-site notice in the Dock Plaza, Dodger after the crew bots' break on the Market Terrace, the haul cutscene on
# the Roof Gardens promenade, and the OUTBOUND pile at the Crane Yard gate. Same pipeline as art/voice_sky_polish.py
# (ElevenLabs eleven_v3 with audio tags in the cast voices -> godot/audio/voice/<id>.ogg):
#   Dodger: one take each, levelled to about -17 LUFS (mono, vorbis q5), speech-to-text checked.
#   Vesk:   the emotion pass of art/voice_vesk.py (2 takes, transcript check, most expressive take wins), -18.8 LUFS.
# The tagged texts also go into audio/voice/script.json "story30" (subtitles; tags stripped). Keep the words the same
# as the code's text in y_story30.gd (a line without its .ogg plays as a subtitle).
#   python3 art/voice_story30.py              # everything not recorded yet (takes are cached in TMP)
#   python3 art/voice_story30.py --script     # only rewrite the script.json rows
#   python3 art/voice_story30.py s30_haul_2   # just these ids
import json, os, sys, difflib, concurrent.futures as cf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_vesk as V
import voice_junk_opening as J

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = os.environ.get('S30_TMP', '/tmp/claude-0/el/story30')
J.TMP = TMP

# id, speaker, tagged line (the subtitle is the line without its [tags]; keep it word for word with the code's text)
LINES = [
 ["s30_notice_1", "dodger", "[reading aloud, in a stiff official voice] 'Notice. This harbour is now a work site. Report for your shift.' [normal voice] Signed: the Foreman."],
 ["s30_notice_2", "vesk", "[dry, unimpressed] Foreman of what?"],
 ["s30_notice_3", "dodger", "[uneasy] Doesn't say. [beat] Everything, maybe?"],
 ["s30_chat_1", "dodger", "[whispering, intrigued] Huh. Even the bots don't know who's in charge."],
 ["s30_haul_1", "dodger", "[whispering, puzzled] Vesk. They're not wrecking the city. [beat] They're packing it."],
 ["s30_haul_2", "vesk", "[low, thoughtful] Nobody takes a city apart for fun. [grim] Somebody's building something."],
 ["s30_haul_3", "dodger", "[whispering, offended] With OUR benches?"],
 ["s30_out_1", "dodger", "[surprised] Hey! The Rusty Kettle's sign. And the plaza benches! [alarmed] They're shipping Skyharbor off-world. In boxes!"],
 ["s30_out_2", "vesk", "[quiet, grim] So whatever he's building, it isn't here. [beat] And it's big."],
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
    if 'story30' in d:
        s = txt.index('"story30": [')
        e = txt.index('\n]', s) + 2
        txt = txt[:s].rstrip().rstrip(',') + txt[e:]
    rows = ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in LINES)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"story30": [\n' + rows + '\n]\n}\n'
    open(p, 'w', encoding='utf-8').write(txt)
    json.load(open(p, encoding='utf-8'))   # still valid

if __name__ == '__main__':
    if '--script' in sys.argv:
        update_script(); sys.exit(0)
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
