# Landmark banter (systems/landmark_banter.gd): one short Vesk / Dodger exchange the first time Vesk passes each
# new landmark. ElevenLabs eleven_v3 with audio tags in the cast voices -> godot/audio/voice/banter_<spot>_<n>.ogg,
# levelled like their other barks (-17 LUFS, peaks under -1.3 dBFS, mono vorbis q5). Every take is checked
# with Scribe speech-to-text; a take that doesn't match its script is recorded again (up to 3 takes).
# The lines (tags included) also go into audio/voice/script.json "banter" so the HUD subtitles them.
#   python3 art/voice_banter.py            # everything
#   python3 art/voice_banter.py old_maggie # one spot
import json, os, re, subprocess, sys, difflib, urllib.request, concurrent.futures as cf
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = '/tmp/claude-0/el/banter'
os.makedirs(TMP, exist_ok=True)
VOICES = {'vesk': '9XZK0IYa8gELFK0AzC6B', 'dodger': 'g1ZuD53LC44Pa8ZFcL0Z'}
STAB = {'vesk': 0.0, 'dodger': 0.5}

# spot -> [(speaker, tagged line)]  (the spots and their triggers are in systems/landmark_banter.gd)
BANTER = {
 'old_maggie': [('dodger', "[reading, amused] Old Maggie. Who names a crane Maggie?"),
                ('vesk', "[gruff, a little fond] Anyone who's sweet-talked her gearbox at four in the morning.")],
 'bertha': [('dodger', "[teasing] Bertha. You two have history?"),
            ('vesk', "[flat] She dropped a container on my truck. [pause] We don't talk.")],
 'grumpy_gull': [('dodger', "[delighted] Grumpy Gull! They named one after you!"),
                 ('vesk', "[annoyed] I am not a gull."),
                 ('dodger', "[smug] Notice you didn't argue the grumpy.")],
 'fish_market': [('dodger', "[disgusted] Sky-fish. Do they smell worse at this altitude?"),
                 ('vesk', "[grimacing] Everything smells worse before coffee.")],
 'khrb': [('dodger', "[excited] K-H-R-B! The station that plays polka at three in the morning!"),
          ('vesk', "[grumbling] I fixed their transmitter once. [pause] They paid me in polka records.")],
 'antenna_farm': [('dodger', "[impressed] Look at all those antennas. It's a hedgehog that picks up radio."),
                  ('vesk', "[sighs] And every one of them needs a man on a ladder in the rain.")],
 'cableway': [('dodger', "[cheerful] The Skyline Cableway! Want me to buy you a ticket?"),
              ('vesk', "[scoffs] I rebuilt that bullwheel. [grumbling] I'm not paying to sit under it.")],
 'barge': [('dodger', "[curious] An airship barge. How does a barge even float up here?"),
           ('vesk', "[dry] Same as you. [pause] Hot air, and nobody asking questions.")],
 'secret_flue': [('vesk', "[skeptical] You want me to kick a wall. Repeatedly."),
                 ('dodger', "[sarcastic, encouraging] Think of it as therapy. With altitude.")],
 'secret_sign': [('vesk', "[groaning] Slide under it. [muttering] My knees just filed a complaint."),
                 ('dodger', "[chipper] I will forward it to the Department of Knees.")],
 'secret_twin': [('vesk', "[suspicious] Who strings two cables side by side and then cuts one?"),
                 ('dodger', "[innocent] Someone with a sense of humour. [pause] Not me. Probably.")],
 'secret_pop': [('vesk', "[wary] A rail that ends in thin air. That's not a rail, that's a dare."),
                ('dodger', "[gleeful] And you never turn down a dare."),
                ('vesk', "[grumbling] I do now. [sighs] Fine.")],
}

def strip(t): return re.sub(r'\[[^\]]*\]\s*', '', t).strip()
def words(t): return re.sub(r"[^a-z' ]", ' ', t.lower().replace('-', ' ')).split()

def tts(who, text, path):
    body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                       'voice_settings': {'stability': STAB[who], 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
    r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICES[who]}?output_format=mp3_44100_128',
                               data=body, headers={'Content-Type': 'application/json'})
    open(path, 'wb').write(urllib.request.urlopen(r, timeout=180).read())

def stt(path):
    bnd = 'bntr7c1'
    data = open(path, 'rb').read()
    body = (f'--{bnd}\r\nContent-Disposition: form-data; name="model_id"\r\n\r\nscribe_v1\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="language_code"\r\n\r\neng\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="tag_audio_events"\r\n\r\nfalse\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="file"; filename="a.mp3"\r\nContent-Type: audio/mpeg\r\n\r\n').encode() + data + f'\r\n--{bnd}--\r\n'.encode()
    r = urllib.request.Request('https://api.elevenlabs.io/v1/speech-to-text', data=body,
                               headers={'Content-Type': f'multipart/form-data; boundary={bnd}'})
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

def line(spot, i):
    who, text = BANTER[spot][i]
    lid = f'banter_{spot}_{i + 1}'
    best = None
    for k in range(3):
        mp3 = f'{TMP}/{lid}__{k}.mp3'
        if not os.path.exists(mp3): tts(who, text, mp3)
        heard = stt(mp3)
        m = difflib.SequenceMatcher(None, words(strip(text)), words(heard)).ratio()
        if best is None or m > best[0]: best = (m, mp3, heard)
        if m >= 0.85: break
    level(best[1], f'{OUT}/{lid}.ogg')
    return lid, who, text, best

if __name__ == '__main__':
    spots = sys.argv[1:] or list(BANTER)
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(line, s, i) for s in spots for i in range(len(BANTER[s]))]):
            try:
                lid, who, text, (m, mp3, heard) = f.result()
                print(f'{lid:26s} {os.path.basename(mp3)[-5]} match {m:.2f} | {heard}', flush=True)
            except Exception as e: print('ERR', e, flush=True)
    # subtitles: the "banter" list in script.json ([id, speaker, tagged text])
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    txt = re.sub(r'"banter": \[\n(?: \[.*\],?\n)*\],\n', '', txt)   # drop an older copy
    rows = ',\n'.join(' ' + json.dumps([f'banter_{s}_{i + 1}', w, t], ensure_ascii=False, separators=(',', ':'))
                      for s in BANTER for i, (w, t) in enumerate(BANTER[s]))
    txt = txt.replace('\n"dodger": {', '\n"banter": [\n' + rows + '\n],\n"dodger": {', 1)
    json.loads(txt)   # still valid
    open(sj, 'w').write(txt)
