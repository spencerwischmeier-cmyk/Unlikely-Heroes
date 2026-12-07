# Flatbed ship SFX (ElevenLabs sound generation) -> godot/audio/sfx/ship_*.ogg
#   python3 art/sfx_ship.py [name...]
# Loops (name ends in _loop) get a short crossfade so they repeat without a click.
import json, os, subprocess, sys, urllib.request
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'sfx')
TMP = '/tmp/claude-0/el/ship'
os.makedirs(TMP, exist_ok=True)
S = {
    # the Flatbed: a scrap-built space pickup truck with a lot of personality
    'ship_horn': ("Old beat-up pickup truck horn, two short wheezy honks then one long proud honk that cracks at the end, "
                  "cartoon, funny and characterful", 2.2),
    'ship_sputter': ("Old junkyard spaceship engine struggling to start: starter whirs, engine coughs and sputters twice, "
                     "metal rattles, then it catches with a rough rumble, cartoon", 3.5),
    'ship_takeoff': ("Rattly scrap-built rocket truck blasts off: four jet engines roar up from a rough idle, loose panels "
                     "clatter, then a big thrust whoosh that climbs away into the sky and fades, cartoon", 6.0),
    'ship_land': ("Heavy old flying truck lands: jets wind down with a sigh, suspension creaks and bounces, a loud metal clunk "
                  "and a hubcap rattles to a stop", 2.6),
    'ship_idle_loop': ("Old scrap-built spaceship idling on a landing pad: lumpy rumbling jet engines, a loose panel buzzing, "
                       "occasional tick and hiss, steady", 6.0),
}
def gen(name):
    text, dur = S[name]
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'duration_seconds': dur, 'prompt_influence': 0.5}).encode()
        r = urllib.request.Request('https://api.elevenlabs.io/v1/sound-generation', data=body, headers={'Content-Type': 'application/json'})
        open(mp3, 'wb').write(urllib.request.urlopen(r, timeout=180).read())
    ogg = os.path.abspath(f'{OUT}/{name}.ogg')
    if name.endswith('_loop'):
        # crossfade the last second into the first so the loop repeats without a click
        import numpy as np
        raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', mp3, '-ac', '1', '-ar', '44100', '-f', 's16le', '-'],
                             capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.int16).astype(np.float32)
        n = 44100
        w = np.linspace(0, 1, n)
        y = x[n:].copy()
        y[-n:] = y[-n:] * (1 - w) + x[:n] * w
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', '44100', '-ac', '1', '-i', '-',
                        '-c:a', 'libvorbis', '-q:a', '4', ogg], input=y.clip(-32768, 32767).astype(np.int16).tobytes(), check=True)
    else:
        fo = 1.2 if name.startswith('ship_takeoff') else 0.15   # sirens die away instead of cutting off
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af',
                        'silenceremove=start_periods=1:start_threshold=-50dB,afade=t=out:st=%.2f:d=%.2f' % (max(0.1, dur - fo), fo),
                        '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
    print(name, os.path.getsize(ogg) // 1024, 'KB', flush=True)
if __name__ == '__main__':
    import concurrent.futures as cf
    with cf.ThreadPoolExecutor(4) as ex:
        fs = {ex.submit(gen, n): n for n in (sys.argv[1:] or list(S))}
        for f in cf.as_completed(fs):
            try: f.result()
            except Exception as e: print('ERR', fs[f], e, flush=True)
