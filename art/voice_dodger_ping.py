# Dodger Ping (systems/dodger_ping.gd): a handful of Dodger lines and two sound effects.
#   voice: ElevenLabs eleven_v3 with audio tags -> godot/audio/voice/dodger_ping*_<n>.ogg, levelled like his other
#          barks (about -17 LUFS, mono, vorbis q5); texts (tags included) go in audio/voice/script.json "dodger".
#   sfx:   ElevenLabs sound generation -> godot/audio/sfx/dodger_ping.ogg (the pulse), dodger_ping_ready.ogg (charged)
#   python3 art/voice_dodger_ping.py
import json, os, subprocess, urllib.request
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio')
OUT = os.path.join(ROOT, 'voice')
SFX = os.path.join(ROOT, 'sfx')
TMP = '/tmp/claude-0/el/dodger_ping'
os.makedirs(TMP, exist_ok=True)
VOICE = 'g1ZuD53LC44Pa8ZFcL0Z'   # "UH Dodger" (/mnt/project-files/audio/voice_ids.json)
L = {
 'pingFirst': ["[excited] Ooh, new trick! Hit my ping button and I'll sniff out bots, shiny stuff, and which way we're going!"],
 'ping': ["[upbeat] Ping! Got 'em marked.", "[playful] Boop! Everybody light up.", "[smug] Scanning... yep. Trouble."],
 'pingFind': ["[excited] Ooh! Something shiny nearby!", "[sly] Hidden stash. I can smell the sprockets."],
 'pingTrail': ["[sighs] We're going in circles. Follow the dots, big guy!"],
}
FX = {
 'dodger_ping': ("Cute cartoon robot sonar ping: a bright rising electronic blip followed by a soft expanding whoosh pulse", 1.3),
 'dodger_ping_ready': ("Tiny cheerful two-note electronic chirp, a small robot saying ready", 0.6),
}

def post(url, body):
    r = urllib.request.Request(url, data=json.dumps(body).encode(), headers={'Content-Type': 'application/json', 'xi-api-key': 'x'})
    return urllib.request.urlopen(r, timeout=180).read()

def gen(kind, i):
    text = L[kind][i]
    name = f'dodger_{kind}_{i + 1}'
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        open(mp3, 'wb').write(post(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=mp3_44100_128',
            {'text': text, 'model_id': 'eleven_v3', 'voice_settings': {'stability': 0.5, 'similarity_boost': 0.8, 'use_speaker_boost': True}}))
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    return name, level(wav, f'{OUT}/{name}.ogg', -17.0)

def level(wav, ogg, lufs):
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(lufs - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '5',
                    os.path.abspath(ogg)], check=True)
    return f'in={li:.1f} gain={gain:.1f}'

def gen_fx(name):
    text, dur = FX[name]
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        open(mp3, 'wb').write(post('https://api.elevenlabs.io/v1/sound-generation', {'text': text, 'duration_seconds': dur, 'prompt_influence': 0.5}))
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af',
                    'silenceremove=start_periods=1:start_threshold=-50dB,afade=t=out:st=%.2f:d=0.15' % max(0.1, dur - 0.15),
                    '-ac', '1', '-ar', '44100', wav], check=True)
    return name, level(wav, f'{SFX}/{name}.ogg', -16.0)

if __name__ == '__main__':
    import concurrent.futures as cf
    jobs = [(gen, (k, i)) for k in L for i in range(len(L[k]))] + [(gen_fx, (n,)) for n in FX]
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(fn, *a) for fn, a in jobs]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
    # add (or refresh) the kinds at the top of the "dodger" block of script.json, one kind per line
    p = f'{OUT}/script.json'
    lines = open(p, encoding='utf-8').read().split('\n')
    lines = [l for l in lines if not any(l.startswith(f' "{k}": ') for k in L)]
    a = lines.index('"dodger": {')
    lines[a + 1:a + 1] = [f' "{k}": {json.dumps(v, ensure_ascii=False)},' for k, v in L.items()]
    open(p, 'w', encoding='utf-8').write('\n'.join(lines))
    json.load(open(p, encoding='utf-8'))   # still valid
