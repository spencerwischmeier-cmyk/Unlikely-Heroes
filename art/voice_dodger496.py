# dodger496 (2026-12-21): Dodger's short lines for the player's milestones (level 1: first find, first side job done,
# first thing bought, a near-death escape, a long swing chain). Dodger's own voice, eleven_v3, half a credit a letter.
# Files: godot/audio/voice/l61_<category>_<n>_1.ogg, played through systems/lines61.gd (the category -> line manifest is
# audio/voice/lines61.json, the text with its direction in audio/voice/script.json "dodger496").
# Levelled to -17 LUFS like voice495's takes (Dodger's median), so vo282 needs no trim for them.
#   python3 art/voice_dodger496.py take <k> [ids]     # record take k (cached in D496_TMP, credits in ledger.tsv)
#   python3 art/voice_dodger496.py put <k> <id>...    # level and install that take
#   python3 art/voice_dodger496.py data               # write the text, the manifest and the loudness envelopes
import base64, json, os, subprocess, sys
import voice_voice495 as V
ROOT = V.ROOT
OUT = f'{ROOT}/godot/audio/voice'
V.TMP = os.environ.get('D496_TMP', '/tmp/d496')
V.CAP = 900   # credits for the whole piece

LINES = {
    'l61_first_find_1_1': "[delighted, giddy] Our very first find! I'm starting a collection!",
    'l61_first_job_1_1': "[proud, excited] First job done! We're professionals now!",
    'l61_first_buy_1_1': "[tickled, playful] Our first purchase! I'm framing the receipt!",
    'l61_escape_1_1': "[huge relieved breath] That was way too close! Same time never?",
    'l61_escape_2_1': "[amazed] You're still in one piece? You're still in one piece!",
    'l61_escape_3_1': "[shaken, then thrilled] Never do that again! But also... wow!",
    'l61_chain_1_1': "[breathless, thrilled] All that, and you never touched the ground!",
    'l61_chain_2_1': "[laughing] You just kept going! Again, again!",
    'l61_chain_3_1': "[cheeky] Who needs floors? Not us!",
}
V.LINES = {k: ('dodger', t) for k, t in LINES.items()}

def envelope(path):
    # the same measure as art/act/voice_env.py
    import numpy as np
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', path, '-ac', '1', '-ar', '8000', '-f', 's16le', '-'], capture_output=True).stdout
    a = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    n = len(a) // 267
    r = np.sqrt((a[:n * 267].reshape(n, 267) ** 2).mean(axis=1))
    r = r / max(float(np.percentile(r, 97)), 1e-4)
    return base64.b64encode(bytes(np.clip(r * 200, 0, 255).astype(np.uint8))).decode()

def data():
    p = f'{OUT}/script.json'
    s = open(p).read()
    if '"dodger496"' not in s:
        rows = ',\n'.join(' ' + json.dumps([k, 'dodger', t], ensure_ascii=False, separators=(',', ':')) for k, t in LINES.items())
        i = s.rindex('}')
        s = s[:i].rstrip() + ',\n"dodger496": [\n' + rows + '\n]\n}' + s[i + 1:]
        json.loads(s)
        open(p, 'w').write(s)
    p = f'{OUT}/lines61.json'
    raw = open(p).read(); m = json.loads(raw)
    for k in LINES:
        cat = k[4:].rsplit('_', 2)[0]
        if [k] not in m.setdefault(cat, []): m[cat].append([k])
    open(p, 'w').write(json.dumps(m, indent=0, ensure_ascii=False) + ('\n' if raw.endswith('\n') else ''))
    p = f'{ROOT}/godot/audio/voice_env.json'
    raw = open(p).read(); e = json.loads(raw)
    for k in LINES: e[k] = envelope(f'{OUT}/{k}.ogg')
    open(p, 'w').write(json.dumps(e, separators=(',', ':')) + ('\n' if raw.endswith('\n') else ''))

if __name__ == '__main__':
    os.makedirs(V.TMP, exist_ok=True)
    if sys.argv[1] == 'data': data()
    elif sys.argv[1] == 'take':
        for lid in sys.argv[3:] or list(LINES): print(*V.take(lid, int(sys.argv[2])))
        print('spent', V.spent())
    else:
        for lid in sys.argv[3:]: print(lid, V.put(lid, int(sys.argv[2]), OUT))
