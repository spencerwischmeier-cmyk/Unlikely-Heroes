"""Weapon feel SFX (2026-11-29): the four blasters' secondaries and surface impacts.
ElevenLabs sound-generation -> trimmed, loudness-levelled ogg in godot/audio/sfx. Re-run is cached in TMP."""
import json, os, subprocess, urllib.request
SFX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'sfx')
TMP = '/tmp/claude-0/el/weapons'
os.makedirs(TMP, exist_ok=True)
FX = {
 'lance_vent': ("Cartoon sci-fi blaster releasing a big charged shot: a sharp crackling electric snap into a bright piercing zap whoosh, short steam vent hiss at the end", 1.1, -15.0),
 'lance_ready': ("Tiny rising electric hum blip, a toy energy gun charge ready tick", 0.5, -20.0),
 'hive_lock': ("Single short crisp electronic target lock beep, video game lock-on blip", 0.5, -20.0),
 'hive_lock_full': ("Quick two-tone rising electronic confirm chirp, all targets locked, cartoon sci-fi", 0.6, -18.0),
 'lobber_airburst': ("Cartoon mid-air bomb pop: a crisp cracking firework bang with a puffy whump, no long tail", 1.0, -14.0),
 'scatter_rack': ("Chunky toy shotgun pump action rack, two quick mechanical clacks, plastic and metal", 0.5, -19.0),
 'impact_metal': ("Small energy bolt hitting sheet metal: a bright short ping clank with a tiny sizzle", 0.5, -19.0),
 'impact_stone': ("Small energy bolt hitting stone: a short crumbly chip crack with grit", 0.5, -19.0),
 'impact_wood': ("Small energy bolt hitting a wooden plank: a short hollow thunk with a splinter crackle", 0.5, -19.0),
}

def post(url, body):
    r = urllib.request.Request(url, data=json.dumps(body).encode(), headers={'Content-Type': 'application/json', 'xi-api-key': 'x'})
    return urllib.request.urlopen(r, timeout=180).read()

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
    text, dur, lufs = FX[name]
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        open(mp3, 'wb').write(post('https://api.elevenlabs.io/v1/sound-generation', {'text': text, 'duration_seconds': dur, 'prompt_influence': 0.55}))
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af',
                    'silenceremove=start_periods=1:start_threshold=-50dB,afade=t=out:st=%.2f:d=0.12' % max(0.1, dur - 0.14),
                    '-ac', '1', '-ar', '44100', wav], check=True)
    return name, level(wav, f'{SFX}/{name}.ogg', lufs)

if __name__ == '__main__':
    import concurrent.futures as cf
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen_fx, n) for n in FX]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
