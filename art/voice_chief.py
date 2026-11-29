# Crew Chief's megaphone orders (systems/audio_space.gd plays them on its "order" move and the half-health
# reinforcement): short robotic shouts in an ElevenLabs library robot voice (not the main cast), run through a
# megaphone chain (band-pass, a little drive) -> godot/audio/voice/chief_<kind>_<n>.ogg at about -14 LUFS.
#   python3 art/voice_chief.py [kind ...]   (only those kinds, e.g. `line medic`)
import json, os, subprocess, urllib.request, concurrent.futures as cf
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')
TMP = '/tmp/claude-0/el/chief'
os.makedirs(TMP, exist_ok=True)
VOICE = '17emZEdpFxzVxRKIMpMN'   # library: "Freaky and Frenzy Robot"
L = {
 'rally': ["RALLY! RALLY!", "Rally up, crew!", "Move it, move it!"],
 'weld': ["Weld it! Weld it!", "Get welding! Now!", "Seal 'em in!"],
 'everybody': ["EVERYBODY IN!", "All hands! Everybody in!"],
 'line': ["Hold the line!", "Nobody gets past!"],        # its hoarding panel goes up (chars/chief_kit.gd)
 'medic': ["MEDIC! MEDIC!", "Somebody tape me up!"],     # it whistles for a Patch Drone
}
MEGAPHONE = 'highpass=f=420,lowpass=f=3600,acompressor=threshold=-18dB:ratio=6:attack=3:release=60,volume=6dB,alimiter=limit=0.7,aecho=0.8:0.5:18:0.18'

def gen(kind, i):
    text = L[kind][i]
    name = f'chief_{kind}_{i + 1}'
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'model_id': 'eleven_multilingual_v2',
                           'voice_settings': {'stability': 0.35, 'similarity_boost': 0.8, 'style': 0.6, 'use_speaker_boost': True}}).encode()
        r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=mp3_44100_128',
                                   data=body, headers={'Content-Type': 'application/json'})
        open(mp3, 'wb').write(urllib.request.urlopen(r, timeout=180).read())
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim + ',' + MEGAPHONE, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-14.0 - li, -1.0 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '4',
                    os.path.abspath(f'{OUT}/{name}.ogg')], check=True)
    os.remove(wav)
    return name, f'in={li:.1f} gain={gain:.1f}'

if __name__ == '__main__':
    import sys
    kinds = sys.argv[1:] or list(L)
    jobs = [(k, i) for k in kinds for i in range(len(L[k]))]
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen, *j) for j in jobs]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
