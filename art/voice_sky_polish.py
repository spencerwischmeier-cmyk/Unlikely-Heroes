# Voices for the Dodger launch / Wind Turbines / Signal Mast polish (level/sky/sky_polish.gd: the crash board by the
# launch crank, the turbine crew's card game on Pier B, the dish deck's request-line radio). Same pipeline as
# art/voice_yard_polish.py: ElevenLabs eleven_v3 with audio tags in the cast voices -> godot/audio/voice/<id>.ogg.
#   Dodger: one take each, levelled to his other barks (about -17 LUFS, mono, vorbis q5), speech-to-text checked
#           (a take whose words drift from the line is reported, not used).
#   Vesk:   the emotion pass of art/voice_vesk.py (2 takes here, transcript check, most expressive take wins),
#           levelled to his story lines (about -19 LUFS).
# The tagged texts also go into audio/voice/script.json "sky_polish" (list rows), so the HUD subtitles them with
# the tags stripped. Lines whose .ogg is missing still play as subtitles (junk_opening.gd say()).
#   python3 art/voice_sky_polish.py              # everything not recorded yet (takes are cached in TMP)
#   python3 art/voice_sky_polish.py skp_board_1  # just these ids
# After a run the six files were nudged to the cast medians of art/loudness_audit.py --voice (Dodger -17.4, Vesk
# -18.7 LUFS) with ffmpeg volume + alimiter (limit 0.84), so they sit with the rest of the cast.
import json, os, sys, difflib, concurrent.futures as cf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_vesk as V
import voice_junk_opening as J

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = os.environ.get('SKY_TMP', '/tmp/claude-0/el/sky_polish')
J.TMP = TMP

# id, speaker, tagged line (the subtitle is the line without its [tags]; keep it word for word with the code's text)
LINES = [
 ["skp_board_1", "dodger", "[proud, then realising] Days since last crash: zero! New record. [beat] Wait."],
 ["skp_board_2", "vesk", "[dry, deadpan] Frame it."],
 ["skp_cards_1", "dodger", "[curious] The turbine crew's card game. [surprised] They walked off mid-hand!"],
 ["skp_cards_2", "vesk", "[peeking, unimpressed] Four aces in that one. [dry] Somebody was cheating anyway."],
 ["skp_radio_1", "dodger", "[delighted] Request line! [listening, judging] Smooth sky jazz. Four out of ten."],
 ["skp_radio_2", "vesk", "[grudging] Leave it on. Beats Grudd."],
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
    if 'sky_polish' in d:
        s = txt.index('"sky_polish": [')
        e = txt.index('\n]', s) + 2
        txt = txt[:s].rstrip().rstrip(',') + txt[e:]
    rows = ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in LINES)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"sky_polish": [\n' + rows + '\n]\n}\n'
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
