# Voices for the batch 7 lines that were subtitle-only: the junkyard opening (level/junkyard/junk_opening.gd: the
# hornet warning, Dodger's route out of the gate, the tram-roof stash, Lucky Clank's jackpot, the plaza reveal) and
# Dodger's Scrap Hoarder callouts (systems/dodger.gd CALLS hoarder_seen / hoarder_scatter).
# ElevenLabs eleven_v3 with audio tags in the cast voices -> godot/audio/voice/<id>.ogg.
#   Dodger: one take each, levelled to his other barks (about -17 LUFS, mono, vorbis q5), as art/voice_dodger_calls.py.
#   Vesk:   the emotion pass of art/voice_vesk.py (several takes, transcript check, most expressive take wins).
# The tagged texts also go into audio/voice/script.json: "junk_opening" (list rows) and the "dodger" block
# (hoarderFirst / hoarder / scatterFirst / scatter), so the HUD subtitles them with the tags stripped.
# Lines whose .ogg is missing still play as subtitles (junk_opening.gd say(), dodger.gd _on_combat_event).
#   python3 art/voice_junk_opening.py            # everything not recorded yet (takes are cached in TMP)
#   python3 art/voice_junk_opening.py junk_hornet_1 dodger_scatter_2   # just these ids
# Needs: ffmpeg, numpy, librosa (Vesk's take picking). xi-api-key is injected by the proxy.
import json, os, sys, subprocess, urllib.request, concurrent.futures as cf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_vesk as V

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = os.environ.get('JUNK_TMP', '/tmp/claude-0/el/junk_opening')
DODGER = 'g1ZuD53LC44Pa8ZFcL0Z'   # "UH Dodger", see voice_ids.json
KEY = os.environ.get('ELEVEN_API_KEY', 'proxy-injected')

# id, speaker, tagged line (the subtitle is the line without its [tags]; keep it word for word with the code's text)
JUNK = [
 ["junk_hornet_1", "dodger", "[alarmed, shouting] A flyer! Your wrench won't reach it. Shoot it down!"],
 ["junk_route_1", "dodger", "[eager, pointing the way] The plaza's down the old tram line! Jump the gap, or grab the cable and ride it in."],
 ["junk_roof_dodger", "dodger", "[gleeful] Somebody stashed crates on the tram roof! [sly] Finders keepers."],
 ["junk_roof_vesk", "vesk", "[mildly surprised] Huh. Somebody's stash. [smug, quiet] Finders keepers."],
 ["junk_clank_vesk", "vesk", "[satisfied chuckle] Ha. [smug] Knew that thing still owed me."],
 ["junk_clank_dodger", "dodger", "[cheering] Jackpot! [teasing] Vesk, you're a natural at vandalism."],
 ["junk_reveal_1", "dodger", "[gasps, awestruck] Whoa! Vesk, look! That beam on the mast. [excited] That's the signal!"],
 ["junk_reveal_2", "vesk", "[dry, unimpressed] Course it's on top of something tall."],
]
# Dodger's Scrap Hoarder callouts -> dodger_<kind>_<n> (dodger.gd CALL_VOICE: hoarder_seen -> hoarder, hoarder_scatter -> scatter)
CALLS = {
 'hoarderFirst': ["[alarmed] Scrap Hoarder! Bolts bounce off that junk wall. Get round the side, or wait till it throws!"],
 'hoarder': ["[urgent] Hoarder! Go round it!", "[urgent] It's hiding behind its junk! Flank it!", "[sly] Wait for the throw, then smack it!"],
 'scatterFirst': ["[laughing] Ha! Its junk's all over the floor. [urgent] Hit it now!"],
 'scatter': ["[excited] It's bare! Go!", "[urgent] Scrap's down, get in!"],
}

def dodger_lines() -> dict:
    d = {r[0]: r[2] for r in JUNK if r[1] == 'dodger'}
    for k, arr in CALLS.items():
        for i, t in enumerate(arr): d[f'dodger_{k}_{i + 1}'] = t
    return d

def dodger_take(lid, text):
    os.makedirs(TMP, exist_ok=True)
    mp3 = f'{TMP}/{lid}.mp3'
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                           'voice_settings': {'stability': 0.5, 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
        r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{DODGER}?output_format=mp3_44100_128',
                                   data=body, headers={'Content-Type': 'application/json', 'xi-api-key': KEY})
        open(mp3, 'wb').write(urllib.request.urlopen(r, timeout=180).read())
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = f'{TMP}/{lid}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-17.0 - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '5',
                    f'{OUT}/{lid}.ogg'], check=True)
    return lid, f'in={li:.1f} gain={gain:.1f}'

def update_script():
    p = f'{OUT}/script.json'
    lines = open(p, encoding='utf-8').read().split('\n')
    # "dodger" block: one kind per line, as art/voice_dodger_calls.py keeps it
    lines = [l for l in lines if not any(l.startswith(f' "{k}": ') for k in CALLS)]
    a = lines.index('"dodger": {'); b = lines.index('},', a)
    if not lines[b - 1].endswith(','): lines[b - 1] += ','
    add = [f' "{k}": {json.dumps(v, ensure_ascii=False)},' for k, v in CALLS.items()]
    add[-1] = add[-1][:-1]
    lines[b:b] = add
    # "junk_opening": its own list block before the closing brace
    txt = '\n'.join(lines)
    d = json.loads(txt)
    if 'junk_opening' in d:
        s = txt.index('"junk_opening": [')
        e = txt.index('\n]', s) + 2
        txt = txt[:s].rstrip().rstrip(',') + txt[e:]
    rows = ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in JUNK)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"junk_opening": [\n' + rows + '\n]\n}\n'
    open(p, 'w', encoding='utf-8').write(txt)
    json.load(open(p, encoding='utf-8'))   # still valid

if __name__ == '__main__':
    want = set(sys.argv[1:])
    sel = lambda lid: (lid in want) if want else not os.path.exists(f'{OUT}/{lid}.ogg')
    dl = {k: v for k, v in dodger_lines().items() if sel(k)}
    vl = {r[0]: r[2] for r in JUNK if r[1] == 'vesk' and sel(r[0])}
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(dodger_take, k, v) for k, v in dl.items()]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
    if vl:
        V.LINES = vl; V.TMP = TMP + '/vesk'
        res = {}
        with cf.ThreadPoolExecutor(4) as ex:
            futs = {ex.submit(V.take, lid, k): (lid, k) for lid in vl for k in range(V.TAKES)}
            for f in cf.as_completed(futs):
                lid, k = futs[f]
                try: res.setdefault(lid, []).append(f.result())
                except Exception as e: print('ERR', lid, k, e, flush=True)
        for lid in vl:
            if lid not in res: continue
            best = V.pick(lid, res[lid]); V.to_ogg(best['mp3'], lid)
            print(f"{lid:20s} take {best['mp3'][-5]} match {best['match']:.2f} score {best['score']:.2f} | {best['heard']}", flush=True)
    print('chars sent (one take each):', sum(len(t) for t in dl.values()) + sum(len(t) for t in vl.values()) * V.TAKES)
    update_script()
