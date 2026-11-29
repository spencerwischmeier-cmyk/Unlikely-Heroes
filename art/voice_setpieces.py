# Set-piece lines (systems/setpieces.gd): Dodger / Vesk calls for the three story set pieces (Runaway Drum,
# Tow Line, Hold the Gate). ElevenLabs eleven_v3 with audio tags in the cast voices -> godot/audio/voice/sp_*.ogg,
# levelled like the other barks (-17 LUFS, peaks under -1.3 dBFS, mono vorbis q5). Each take is checked with
# Scribe speech-to-text; a clear mismatch gets one more take (credits: ~600 characters for the whole set).
# The lines (tags included) also go into audio/voice/script.json "setpiece" so the HUD subtitles them.
#   python3 art/voice_setpieces.py              # everything
#   python3 art/voice_setpieces.py sp_gate_1    # one line
import json, os, re, subprocess, sys, difflib, urllib.request, concurrent.futures as cf
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = '/tmp/claude-0/el/setpiece'
os.makedirs(TMP, exist_ok=True)
VOICES = {'vesk': '9XZK0IYa8gELFK0AzC6B', 'dodger': 'g1ZuD53LC44Pa8ZFcL0Z'}
STAB = {'vesk': 0.0, 'dodger': 0.5}

LINES = [
 ('sp_drum_1', 'dodger', "[panicking] Vesk! Big rolling thing! Behind you! RUN!"),
 ('sp_drum_2', 'vesk', "[running, out of breath, grumbling] I. Hate. Running."),
 ('sp_drum_3', 'dodger', "[relieved, giddy] Cable drum: flattened. Somebody up there really wants us gone."),
 ('sp_lift_1', 'dodger', "[alarmed] Tow barge! Grudd's hooked the lift! Smash the clamps!"),
 ('sp_lift_2', 'vesk', "[gruff, annoyed] Nobody tows my ride."),
 ('sp_lift_fail', 'dodger', "[dizzy] Aaand we're back at the pier. Again!"),
 ('sp_gate_1', 'dodger', "[urgent] Gate's jammed! I'll cut the lock. Keep the bots behind the line!"),
 ('sp_gate_stall', 'dodger', "[yelping] Bot over the line! I can't work like this!"),
 ('sp_gate_rumble', 'vesk', "[low, uneasy] Feel that? Something big is pacing in there."),
 ('sp_gate_done', 'dodger', "[triumphant, then nervous] Lock's cut! [pause] Why is the ground still shaking?"),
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
    return lid, who, text, best

if __name__ == '__main__':
    ids = sys.argv[1:] or list(BY_ID)
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(line, i) for i in ids]):
            try:
                lid, who, text, (m, mp3, heard) = f.result()
                print(f'{lid:16s} take {os.path.basename(mp3)[-5]} match {m:.2f} | {heard}', flush=True)
            except Exception as e: print('ERR', e, flush=True)
    # subtitles: the "setpiece" list in script.json ([id, speaker, tagged text])
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    txt = re.sub(r'"setpiece": \[\n(?: \[.*\],?\n)*\],\n', '', txt)   # drop an older copy
    rows = ',\n'.join(' ' + json.dumps(list(l), ensure_ascii=False, separators=(',', ':')) for l in LINES)
    txt = txt.replace('\n"dodger": {', '\n"setpiece": [\n' + rows + '\n],\n"dodger": {', 1)
    json.loads(txt)   # still valid
    open(sj, 'w').write(txt)
