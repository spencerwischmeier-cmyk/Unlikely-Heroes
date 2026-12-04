# Voices for Dodger's lines that were still subtitle-only after the 2026-12-04 content burst:
#   us_*  the unstick callouts (systems/unstick.gd: the last hidden bots of a fight, or "the fight's back this way")
#   ws_*  the Scrapline secret hints (level/areas/w_secrets.gd, one per hidden route)
# and a clearer re-take of yp_row_half ("Half of them down!", level/yard/yard_polish.gd; speech-to-text heard the
# old take as "Hammer them down").
# Same pipeline as art/voice_yard_polish.py: ElevenLabs eleven_v3 with audio tags in Dodger's voice, one take each,
# trimmed and levelled to his other barks (about -17 LUFS, mono, vorbis q5) -> godot/audio/voice/<id>.ogg.
# Every take is speech-to-text checked; a take whose words drift (match < 0.8) gets another take (up to TAKES),
# and the best match wins. A line that never matches is reported and left unrecorded (it stays a subtitle).
# The tagged texts go into audio/voice/script.json "callouts13" (list rows), so the HUD subtitles them with the
# tags stripped. Lines whose .ogg is missing (or `--no-new-voice4`) still show as subtitles, as before.
#   python3 art/voice_callouts13.py              # everything not recorded yet (takes are cached in TMP)
#   python3 art/voice_callouts13.py yp_row_half  # just these ids (re-take)
import json, os, sys, shutil, difflib, concurrent.futures as cf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voice_vesk as V
import voice_junk_opening as J

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = os.environ.get('CALLOUTS_TMP', '/tmp/claude-0/el/callouts13')
TAKES = int(os.environ.get('TAKES', '3'))
J.TMP = TMP

# id, speaker, tagged line (the subtitle is the line without its [tags]; keep it word for word with the code's text)
LINES = [
 # unstick.gd LINES_ONE / LINES_BACK / LINES_TWO (same order)
 ["us_one_1", "dodger", "[urgent, pointing] One left! It's hiding over there!"],
 ["us_one_2", "dodger", "[eager] Last one! It's round the back, follow me!"],
 ["us_one_3", "dodger", "[excited] There's one more! Over here!"],
 ["us_back_1", "dodger", "[calling out] Hey! The fight's back this way!"],
 ["us_back_2", "dodger", "[teasing, urgent] Wrong way, big guy! Grudd's bots are back here!"],
 ["us_two_1", "dodger", "[sly, pointing] Two left! One's skulking over there!"],
 ["us_two_2", "dodger", "[eager] Couple more! One's hiding this way!"],
 # w_secrets.gd hints (ws_<key>_1)
 ["ws_flue_1", "dodger", "[helpful, upbeat] Two walls that close together? Bounce between them. Kick, kick, kick."],
 ["ws_sign_1", "dodger", "[curious, conspiratorial] Something shiny under that sign. Dash, then keep holding it - slide!"],
 ["ws_twin_1", "dodger", "[urgent] That near line's snapped. Hop to the other one before you run out of rail!"],
 ["ws_pop_1", "dodger", "[excited] That line just stops. Jump right at the end and it'll fling you!"],
]
# re-takes of lines that live in another block of script.json (only recorded when named on the command line)
RETAKE = {"yp_row_half": "[urgent, clearly] Half of them down! Here, a repair cell. More coming!"}

def match(text, heard):
    return difflib.SequenceMatcher(None, V.words(V.strip(text)), V.words(heard)).ratio()

def record(lid, text):
    """takes until one matches; the best one becomes OUT/<lid>.ogg. Returns (lid, report, chars sent)."""
    best = None; sent = 0
    for k in range(TAKES):
        tid = f'{lid}.t{k}'
        if not os.path.exists(f'{TMP}/{tid}.mp3'): sent += len(text)
        _, info = J.dodger_take(tid, text)
        heard = V.stt(f'{TMP}/{tid}.mp3')
        m = match(text, heard)
        if best is None or m > best[1]: best = (tid, m, heard, info)
        if m >= 0.8: break
    tid, m, heard, info = best
    for k in range(TAKES):
        p = f'{OUT}/{lid}.t{k}.ogg'
        if os.path.exists(p) and f'{lid}.t{k}' != tid: os.remove(p)
    if m >= 0.8: shutil.move(f'{OUT}/{tid}.ogg', f'{OUT}/{lid}.ogg'); flag = ''
    else: os.remove(f'{OUT}/{tid}.ogg'); flag = '  <-- NOT USED (transcript drifts)'
    return lid, f'{info} take {tid[-1]} match {m:.2f} | {heard}{flag}', sent

def update_script():
    p = f'{OUT}/script.json'
    txt = open(p, encoding='utf-8').read()
    d = json.loads(txt)
    if 'callouts13' in d:
        s = txt.index('"callouts13": [')
        e = txt.index('\n]', s) + 2
        txt = txt[:s].rstrip().rstrip(',') + txt[e:]
    rows = ',\n'.join(' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) for r in LINES)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"callouts13": [\n' + rows + '\n]\n}\n'
    open(p, 'w', encoding='utf-8').write(txt)
    json.load(open(p, encoding='utf-8'))   # still valid

if __name__ == '__main__':
    want = set(sys.argv[1:])
    os.makedirs(TMP, exist_ok=True)
    allv = {r[0]: r[2] for r in LINES}; allv.update(RETAKE)
    sel = {k: v for k, v in allv.items() if (k in want if want else (k not in RETAKE and not os.path.exists(f'{OUT}/{k}.ogg')))}
    total = 0
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(record, k, v) for k, v in sel.items()]):
            try:
                lid, rep, sent = f.result(); total += sent
                print(f'{lid:14s} {rep}', flush=True)
            except Exception as e: print('ERR', e, flush=True)
    print('chars sent:', total)
    update_script()
