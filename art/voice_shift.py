# "Shift Whistle" cutscene lines (scripts/cutscene/scene_shift.gd, plays after the dock turbines restart).
# ElevenLabs eleven_v3 with audio tags in the cast voices -> godot/audio/voice/cs_sh_*.ogg, levelled like the
# other lines (-17 LUFS, peaks under -1.3 dBFS, mono vorbis q5). Grudd's line comes out of a scrapped bot's
# tiny speaker, so it gets a tinny band-pass + crunch after levelling. Each take is checked with Scribe
# speech-to-text; a clear mismatch gets one more take (~450 characters for the set).
# The lines (tags included) also go into audio/voice/script.json "shift" so the cutscene subtitles them.
#   python3 art/voice_shift.py              # everything
#   python3 art/voice_shift.py cs_sh_vesk_1 # one line
import json, os, re, subprocess, sys, difflib, urllib.request, concurrent.futures as cf
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = '/tmp/claude-0/el/shift'
os.makedirs(TMP, exist_ok=True)
VOICES = {'vesk': '9XZK0IYa8gELFK0AzC6B', 'dodger': 'g1ZuD53LC44Pa8ZFcL0Z', 'grudd': 'NF7LV4rCKgbIYMOHbeW2'}
STAB = {'vesk': 0.0, 'dodger': 0.5, 'grudd': 0.5}

LINES = [
 ('cs_sh_vesk_1', 'vesk', "[quiet, almost admiring, turning a metal plate over] Triple bead weld. [beat] Nobody welds like this anymore."),
 ('cs_sh_dodger_1', 'dodger', "[matter-of-fact] You do."),
 ('cs_sh_vesk_2', 'vesk', "[long pause] ... [gruff, closing the subject] Like I said. Nobody."),
 ('cs_sh_grudd_1', 'grudd', "[cheerful, booming, through static] Attention, crew! Shift two starts in five minutes. Report to the mast. No dawdling!"),
 ('cs_sh_dodger_2', 'dodger', "[reading aloud, chirpy] Little stamp on the back. Inspected and approved. [beat, a bit puzzled] Huh. Who inspects the inspectors?"),
 ('cs_sh_vesk_3', 'vesk', "[low, gruff] Ride home first. Questions later."),
]
BY_ID = {l[0]: l for l in LINES}

def strip(t): return re.sub(r'\[[^\]]*\]\s*', '', t).strip()
def words(t): return re.sub(r"[^a-z' ]", ' ', t.lower().replace('-', ' ')).split()

def tts(who, text, path):
    body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                       'voice_settings': {'stability': STAB[who], 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
    r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICES[who]}?output_format=mp3_44100_128',
                               data=body, headers={'Content-Type': 'application/json', 'xi-api-key': 'dummy'})
    open(path, 'wb').write(urllib.request.urlopen(r, timeout=180).read())

def stt(path):
    bnd = 'bntr7c1'
    data = open(path, 'rb').read()
    body = (f'--{bnd}\r\nContent-Disposition: form-data; name="model_id"\r\n\r\nscribe_v1\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="language_code"\r\n\r\neng\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="tag_audio_events"\r\n\r\nfalse\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="file"; filename="a.mp3"\r\nContent-Type: audio/mpeg\r\n\r\n').encode() + data + f'\r\n--{bnd}--\r\n'.encode()
    r = urllib.request.Request('https://api.elevenlabs.io/v1/speech-to-text', data=body,
                               headers={'Content-Type': f'multipart/form-data; boundary={bnd}', 'xi-api-key': 'dummy'})
    return json.loads(urllib.request.urlopen(r, timeout=180).read()).get('text', '')

def level(mp3, ogg):
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = mp3[:-4] + '.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-17.0 - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
    os.remove(wav)

def line(lid):
    _, who, text = BY_ID[lid]
    best = None
    for k in range(2):
        mp3 = f'{TMP}/{lid}__{k}.mp3'
        if not os.path.exists(mp3): tts(who, text, mp3)
        heard = stt(mp3)
        m = difflib.SequenceMatcher(None, words(strip(text)), words(heard)).ratio()
        if best is None or m > best[0]: best = (m, mp3, heard)
        if m >= 0.7: break
    level(best[1], f'{OUT}/{lid}.ogg')
    if who == 'grudd':   # out of a scrapped bot's tiny speaker
        raw = f'{TMP}/{lid}_clean.ogg'
        os.replace(f'{OUT}/{lid}.ogg', raw)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw, '-af',
                        'highpass=f=450,lowpass=f=3400,acrusher=bits=10:mix=0.35,volume=2.5dB,alimiter=limit=0.85',
                        '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', f'{OUT}/{lid}.ogg'], check=True)
    return lid, who, text, best

if __name__ == '__main__':
    ids = sys.argv[1:] or list(BY_ID)
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(line, i) for i in ids]):
            try:
                lid, who, text, (m, mp3, heard) = f.result()
                print(f'{lid:16s} take {os.path.basename(mp3)[-5]} match {m:.2f} | {heard}', flush=True)
            except Exception as e: print('ERR', e, flush=True)
    # subtitles: the "shift" list in script.json ([id, speaker, tagged text])
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    txt = re.sub(r'"shift": \[\n(?: \[.*\],?\n)*\],\n', '', txt)   # drop an older copy
    # Grudd's line is subtitled as the bot's speaker (nobody has seen him yet): speaker "speaker"
    rows = ',\n'.join(' ' + json.dumps([l[0], 'speaker' if l[1] == 'grudd' else l[1], l[2]], ensure_ascii=False, separators=(',', ':')) for l in LINES)
    txt = txt.replace('\n"dodger": {', '\n"shift": [\n' + rows + '\n],\n"dodger": {', 1)
    json.loads(txt)   # still valid
    open(sj, 'w').write(txt)
