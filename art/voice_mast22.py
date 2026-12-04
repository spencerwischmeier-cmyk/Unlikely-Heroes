# Voices for the mast22 pass (level/areas/y_mast_flow.gd and the Container Row pit stop in level/areas/y_late_flow.gd).
# Same pipeline as art/voice_yard_polish.py: ElevenLabs eleven_v3 with audio tags in Dodger's cast voice
# (voice_junk_opening.dodger_take: stability 0.5, similarity 0.8, speaker boost) -> godot/audio/voice/<id>.ogg,
# one take each, levelled to his other lines (about -17 LUFS, the cast median; mono, vorbis q5), speech-to-text
# checked (a take whose words drift from the line is reported and not kept).
# The tagged texts also go into audio/voice/script.json "mast22" (list rows), so the HUD subtitles them with the
# tags stripped.
#   python3 art/voice_mast22.py               # everything not recorded yet (takes are cached in TMP)
#   python3 art/voice_mast22.py m22_pitstop   # just these ids
import json, os, sys, difflib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_vesk as V
import voice_junk_opening as J

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = os.environ.get('MAST22_TMP', '/tmp/claude-0/el/mast22')
J.TMP = TMP

# id, speaker, tagged line (the subtitle is the line without its [tags])
LINES = [
 ["m22_pitstop", "dodger", "[brisk, cheerful] Pit stop! Hold still... [proud] there. Fresh cells, same old grump."],
 # the mast's loudspeaker as Vesk reaches the pylon top (Grudd's voice, not named yet: subtitled LOUDSPEAKER, as the
 # shift cutscene's bot speaker; the broadcast after the dish is where he shows his face)
 ["m22_mast_pa", "loudspeaker", "[booming loudspeaker announcement, cheerful] Attention, shift two! The relay dish stays "
  "pointed at nothing until the big broadcast. Hands off the cranks. That means you, seagulls."],
]
GRUDD_LIKE = {"loudspeaker"}   # Grudd's voice (art/voice_story17.py settings) through a big tinny horn

def update_script():
    p = f'{OUT}/script.json'
    txt = open(p, encoding='utf-8').read()
    d = json.loads(txt)
    if 'mast22' in d:
        s = txt.index('"mast22": [')
        e = txt.index('\n]', s) + 2
        txt = txt[:s].rstrip().rstrip(',') + txt[e:]
    rows = ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in LINES)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"mast22": [\n' + rows + '\n]\n}\n'
    open(p, 'w', encoding='utf-8').write(txt)
    json.load(open(p, encoding='utf-8'))   # still valid

if __name__ == '__main__':
    want = set(sys.argv[1:])
    sel = lambda lid: (lid in want) if want else not os.path.exists(f'{OUT}/{lid}.ogg')
    dl = {r[0]: r[2] for r in LINES if r[1] == 'dodger' and sel(r[0])}
    for k, v in dl.items():
        lid, info = J.dodger_take(k, v)
        heard = V.stt(f'{TMP}/{lid}.mp3')
        match = difflib.SequenceMatcher(None, V.words(V.strip(v)), V.words(heard)).ratio()
        flag = '' if match >= 0.8 else '  <-- CHECK (transcript drifts)'
        if match < 0.8: os.remove(f'{OUT}/{lid}.ogg')
        print(f'{lid:16s} {info} match {match:.2f} | {heard}{flag}', flush=True)
    gl = {r[0]: r[2] for r in LINES if r[1] in GRUDD_LIKE and sel(r[0])}
    if gl:
        import subprocess
        import voice_story17 as G
        os.makedirs(TMP, exist_ok=True)
        for lid, text in gl.items():
            best = None
            for k in range(2):     # a second take only if the first one's words drift
                mp3 = f'{TMP}/{lid}__{k}.mp3'
                if not os.path.exists(mp3): G.tts('grudd', text, mp3)
                heard = G.stt(mp3)
                m = difflib.SequenceMatcher(None, G.words(G.strip(text)), G.words(heard)).ratio()
                if best is None or m > best[0]: best = (m, mp3, heard)
                if m >= 0.8: break
            clean = f'{TMP}/{lid}_clean.ogg'
            G.level(best[1], clean)          # -17 LUFS, peaks under -1.3 dBFS
            subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', clean, '-af',
                            'highpass=f=320,lowpass=f=4200,acrusher=bits=11:mix=0.25,aecho=0.8:0.5:90:0.18,volume=1.5dB,alimiter=limit=0.85',
                            '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', f'{TMP}/{lid}_horn.ogg'], check=True)
            G.level(f'{TMP}/{lid}_horn.ogg', f'{OUT}/{lid}.ogg')   # the horn takes ~5 dB off: back to the PA lines' level
            print(f'{lid:16s} take {best[1][-5]} match {best[0]:.2f} | {best[2]}', flush=True)
    print('chars sent:', sum(len(t) for t in dl.values()) + sum(len(t) for t in gl.values()))
    update_script()
