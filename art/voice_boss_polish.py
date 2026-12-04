# Crane Bot polish lines (scripts/chars/crane_polish.gd, Dodger's boss_deck / boss_drained calls in systems/dodger.gd):
# Foreman Grudd yelling Overtime over the yard speaker, Dodger's Live Deck and blown-fuse calls, Vesk clocking the
# crane out after the last blow. Same recipe as art/voice_shift.py: ElevenLabs eleven_v3 in the cast voices, each
# take checked with Scribe speech-to-text (one retake on a clear mismatch), levelled to -17 LUFS (peaks under
# -1.3 dBFS), mono vorbis q5 -> godot/audio/voice/<id>.ogg. Grudd's line gets a yard-speaker band-pass + crunch.
# The lines (tags included) go into audio/voice/script.json "boss_polish" so they are subtitled.
# `--no-boss-polish` leaves the fight (and these lines) as before.
#   python3 art/voice_boss_polish.py              # everything
#   python3 art/voice_boss_polish.py bp_vesk_clockout
import json, os, re, subprocess, sys, difflib, urllib.request, concurrent.futures as cf
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = '/tmp/claude-0/el/boss_polish'
os.makedirs(TMP, exist_ok=True)
VOICES = {'vesk': '9XZK0IYa8gELFK0AzC6B', 'dodger': 'g1ZuD53LC44Pa8ZFcL0Z', 'grudd': 'NF7LV4rCKgbIYMOHbeW2'}
STAB = {'vesk': 0.0, 'dodger': 0.5, 'grudd': 0.5}

LINES = [
 ('bp_grudd_overtime', 'grudd', "[crackly loudspeaker, furious] Unit Seven! You're on OVERTIME! Put the whole deck on the mains!"),
 ('dodger_deckFirst_1', 'dodger', "[alarmed] The deck's going live! Get on a dark plate, or jump up on a block!"),
 ('dodger_deck_1', 'dodger', "[urgent] Deck's sparking! Dark plates!"),
 ('dodger_deck_2', 'dodger', "[shouting] The floor is live! Get up high!"),
 ('dodger_drainedFirst_1', 'dodger', "[excited] It blew its own fuse! Hit it now!"),
 ('dodger_drained_1', 'dodger', "[urgent] Fuse is out! Now!"),
 ('bp_vesk_clockout', 'vesk', "[gruff, satisfied] And... clocked out."),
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
    if who == 'grudd':   # over the yard's tannoy
        raw = f'{TMP}/{lid}_clean.ogg'
        os.replace(f'{OUT}/{lid}.ogg', raw)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', raw, '-af',
                        'highpass=f=300,lowpass=f=4200,acrusher=bits=11:mix=0.25,aecho=0.8:0.5:60:0.25,volume=7.5dB,alimiter=limit=0.85',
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
    # subtitles: the "boss_polish" list in script.json ([id, speaker, tagged text])
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    txt = re.sub(r'"boss_polish": \[\n(?: \[.*\],?\n)*\],\n', '', txt)   # drop an older copy
    rows = ',\n'.join(' ' + json.dumps(list(l), ensure_ascii=False, separators=(',', ':')) for l in LINES)
    txt = txt.replace('\n"dodger": {', '\n"boss_polish": [\n' + rows + '\n],\n"dodger": {', 1)
    json.loads(txt)   # still valid
    open(sj, 'w').write(txt)
