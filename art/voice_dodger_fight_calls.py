# Voices for Dodger's Spot Welder and Crew Chief callouts (systems/dodger.gd CALLS welder_* / chief_*), which were
# subtitle-only. Same recipe as art/voice_junk_opening.py: ElevenLabs eleven_v3 in Dodger's voice, one take each,
# trimmed, levelled to about -17 LUFS (peak <= -1.3 dB), mono vorbis q5 -> godot/audio/voice/dodger_<kind>_<n>.ogg.
# Kinds follow dodger.gd CALL_VOICE (welder_seen -> welder, welder_vent -> vent, chief_seen -> chief, chief_rally ->
# rally, ...). About 0.45 credits a character on eleven_v3: the whole set is ~620 credits.
# The tagged texts go into audio/voice/script.json's "dodger" block so the HUD subtitles them with the tags stripped.
# `--no-new-voice3` (snd.gd NEW_VOICE3) leaves them as subtitles only, as before.
#   python3 art/voice_dodger_fight_calls.py              # everything not recorded yet (takes cached in TMP)
#   python3 art/voice_dodger_fight_calls.py --check      # speech-to-text check of the recorded files
# Needs: ffmpeg. xi-api-key is injected by the proxy.
import json, os, sys, urllib.request, concurrent.futures as cf, uuid
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_junk_opening as J

ROOT = J.ROOT
OUT = J.OUT
J.TMP = os.environ.get('FIGHT_TMP', '/tmp/claude-0/el/fight_calls')
KEY = J.KEY

# kind -> lines, word for word with dodger.gd CALLS once the [tags] are stripped (index n-1 there == _n here)
CALLS = {
 'welderFirst': ["[alarmed] Spot Welder! It torches a line across the floor. Hop the bead when it gets to you!"],
 'welder': ["[urgent] Welder! Watch the chalk line!", "[shouting] Hot bead coming! Hop!", "[urgent] Sparky's back. Jump!"],
 'ventFirst': ["[excited] It's overheated and venting! Smack it while it cools off!"],
 'vent': ["[urgent] Steam's up! Wrench it!", "[excited] It's cooling off, get in there!", "[shouting] Overheated! Now!"],
 'chiefFirst': ["[alarmed] That's the Crew Chief! Knock out the boss and the whole crew falls apart!"],
 'chief': ["[groans] The Chief again!"],
 'rallyFirst': ["[urgent] He's rallying them! Go for the Chief!"],
 'rally': ["[shouting] Rally call! Hit the boss!", "[annoyed] He's whipping them up again!", "[groans] Megaphone! Ugh."],
 'dazedFirst': ["[laughing] Ha! Bulldozed a railing. Hit him while he's seeing stars!"],
 'dazed': ["[urgent] He's dizzy! Now!", "[smug] Wall one, Chief nil!", "[excited] Seeing stars! Hit him!"],
 'downFirst': ["[cheering] The Chief's down! Look at them run!"],
 'down': ["[laughing] Crew's scattering!"],
 'shieldFirst': ["[urgent] He's hiding behind a sign! Get round the side, or vent a lance right through it!"],
 'shield': ["[urgent] Panel's up! Flank him!", "[shouting] Round the side!", "[excited] Lance it!"],
 'medicFirst': ["[alarmed] He's called a medic! Swat that Patch Drone before it tapes him back up!"],
 'medic': ["[urgent] Medic drone! Get it!"],
 'friedFirst': ["[laughing] Ha! Fried his circuits on the junction! Hit him now!"],
 'fried': ["[excited] Zapped! Now!", "[gleeful] Extra crispy!", "[urgent] Crackly! Get him!"],
 'flattenedFirst': ["[laughing] Dropped the counterweight on him! He's seeing stars!"],
 'flattened': ["[gleeful] Squashed! Hit him!", "[smug] Pancaked!"],
}

def lines() -> dict:
    d = {}
    for k, arr in CALLS.items():
        for i, t in enumerate(arr):
            d[f'dodger_{k}_{i + 1}'] = t
    return d

def update_script():
    # "dodger" block: one kind per line, as art/voice_dodger_calls.py keeps it
    p = f'{OUT}/script.json'
    lines_ = open(p, encoding='utf-8').read().split('\n')
    # only inside the "dodger" block: other blocks share kind names (vesk "crack" was once wiped this way)
    a = lines_.index('"dodger": {'); b = lines_.index('},', a)
    lines_[a + 1:b] = [l for l in lines_[a + 1:b] if not any(l.startswith(f' "{k}": ') for k in CALLS)]
    b = lines_.index('},', a)
    if not lines_[b - 1].endswith(','): lines_[b - 1] += ','
    add = [f' "{k}": {json.dumps(v, ensure_ascii=False)},' for k, v in CALLS.items()]
    add[-1] = add[-1][:-1]
    lines_[b:b] = add
    open(p, 'w', encoding='utf-8').write('\n'.join(lines_))
    json.load(open(p, encoding='utf-8'))   # still valid

def stt(path):
    bnd = uuid.uuid4().hex
    data = open(path, 'rb').read()
    body = (f'--{bnd}\r\nContent-Disposition: form-data; name="model_id"\r\n\r\nscribe_v1\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="file"; filename="a.ogg"\r\nContent-Type: audio/ogg\r\n\r\n').encode() + data + f'\r\n--{bnd}--\r\n'.encode()
    r = urllib.request.Request('https://api.elevenlabs.io/v1/speech-to-text', data=body,
                               headers={'Content-Type': f'multipart/form-data; boundary={bnd}', 'xi-api-key': KEY})
    return json.loads(urllib.request.urlopen(r, timeout=120).read())['text']

if __name__ == '__main__':
    ll = lines()
    if '--check' in sys.argv:
        import re
        with cf.ThreadPoolExecutor(4) as ex:
            futs = {ex.submit(stt, f'{OUT}/{k}.ogg'): k for k in ll if os.path.exists(f'{OUT}/{k}.ogg')}
            for f in cf.as_completed(futs):
                k = futs[f]; want = re.sub(r'\[[^\]]*\]\s*', '', ll[k]).strip()
                print(f'{k:24s} | want: {want} | heard: {f.result().strip()}', flush=True)
        sys.exit()
    want = set(a for a in sys.argv[1:] if not a.startswith('-'))
    todo = {k: v for k, v in ll.items() if (k in want) if want} if want else {k: v for k, v in ll.items() if not os.path.exists(f'{OUT}/{k}.ogg')}
    print('chars to send:', sum(len(t) for t in todo.values()), flush=True)
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(J.dodger_take, k, v) for k, v in todo.items()]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
    update_script()
