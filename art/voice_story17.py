# Skyharbor story pass (story17) lines.
#   cs_tease_grudd_file  the outro stinger: Grudd reads a junkyard file aloud (the "brass paperweight" plant)
#                        -> godot/audio/voice/cs_tease_grudd_file.ogg, levelled like the other cast lines
#                        (-17 LUFS, peaks under -1.3 dBFS, mono vorbis q5), subtitled from script.json "cinematics".
#   yard_pa_3            the Crane Yard PA's Employee-of-the-Month joke, re-said to match the broadcast (Grudd is
#                        Employee of the Month, every month) and the outro (the crane was Employee of the WEEK)
#                        -> godot/audio/voice/yard_pa_3.mp3 (the yard PA loads mp3; text in level/yard/yard_life.gd).
# ElevenLabs eleven_v3 in Grudd's voice; each take is checked with Scribe speech-to-text, a clear mismatch gets
# one more take (~350 characters for the set).
#   python3 art/voice_story17.py            # everything
#   python3 art/voice_story17.py yard_pa_3  # one line
import json, os, re, subprocess, sys, difflib, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = '/tmp/claude-0/el/story17'
os.makedirs(TMP, exist_ok=True)
VOICES = {'grudd': 'NF7LV4rCKgbIYMOHbeW2'}
STAB = {'grudd': 0.5}

LINES = [
 ('cs_tease_grudd_file', 'grudd', "[reading aloud to himself, bored, flipping pages] Skyharbor. Junkyard. One chair... eaten. "
  "One coffee maker... clocked in. One brass paperweight. [snorts, baffled] Who writes down a PAPERWEIGHT?"),
 ('yard_pa_3', 'grudd', "[booming loudspeaker announcement, cheerful] Employee of the Week: the Crane Bot. Again. "
  "Employee of the Month: me. Obviously. Try harder, everybody else."),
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

def level(mp3, out):
    """trim silence, -17 LUFS with peaks under -1.3 dBFS, mono; vorbis q5 (.ogg) or mp3 128k (.mp3)"""
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = mp3[:-4] + '.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-17.0 - li, -1.3 - peak)
    codec = ['-c:a', 'libvorbis', '-q:a', '5'] if out.endswith('.ogg') else ['-c:a', 'libmp3lame', '-b:a', '128k']
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB'] + codec + [out], check=True)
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
        if m >= 0.8: break
    level(best[1], f'{OUT}/{lid}.' + ('mp3' if lid.startswith('yard_pa') else 'ogg'))
    return lid, who, text, best

if __name__ == '__main__':
    ids = sys.argv[1:] or list(BY_ID)
    for i in ids:
        lid, who, text, (m, mp3, heard) = line(i)
        print(f'{lid:20s} take {os.path.basename(mp3)[-5]} match {m:.2f} | {heard}', flush=True)
    # subtitles: the stinger line goes into script.json "cinematics" after cs_tease_grudd_1 (the PA's text lives
    # in yard_life.gd LINES)
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    row = ' ' + json.dumps(['cs_tease_grudd_file', 'grudd', BY_ID['cs_tease_grudd_file'][2]], ensure_ascii=False, separators=(',', ':')) + ',\n'
    txt = re.sub(r' \["cs_tease_grudd_file".*\],\n', '', txt)
    anchor = re.search(r' \["cs_tease_narr_1".*\],\n', txt)
    txt = txt[:anchor.end()] + row + txt[anchor.end():]
    json.loads(txt)   # still valid
    open(sj, 'w').write(txt)
