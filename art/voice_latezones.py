# Dodger's wayfinding lines for the late sky zones (WIND TURBINES, SIGNAL MAST; systems/sky_zones.gd, --no-late-polish)
# ElevenLabs eleven_v3 -> godot/audio/voice/<id>.ogg, levelled like his other barks (about -17 LUFS, mono, vorbis q5).
# The rows (tags included) go in audio/voice/script.json under "latezones".
#   python3 art/voice_latezones.py
import json, os, subprocess, urllib.request
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')
TMP = '/tmp/claude-0/el/latezones'
os.makedirs(TMP, exist_ok=True)
VOICE = 'g1ZuD53LC44Pa8ZFcL0Z'   # "UH Dodger"
ROWS = [
 ['sky_turbines_jam_1', 'dodger', "[urgent] Bot on the breaker! Bonk it off or the spin-up stalls!"],
 ['sky_turbines_next_1', 'dodger', "[cheerful] One spinning! The next breaker's out on the far pier. Ride the rail!"],
 ['sky_mast_spire_1', 'dodger', "[excited] Last crank's up top! Round and round the spire catwalk. Go, go!"],
]

def gen(row):
    name, _, text = row
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                           'voice_settings': {'stability': 0.5, 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
        r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=mp3_44100_128',
                                   data=body, headers={'Content-Type': 'application/json', 'xi-api-key': 'proxy-injected'})
        open(mp3, 'wb').write(urllib.request.urlopen(r, timeout=180).read())
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-17.0 - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '5',
                    os.path.abspath(f'{OUT}/{name}.ogg')], check=True)
    return name, f'in={li:.1f} gain={gain:.1f}'

if __name__ == '__main__':
    for row in ROWS: print(*gen(row), flush=True)
    p = f'{OUT}/script.json'
    lines = open(p, encoding='utf-8').read().split('\n')
    if '"latezones": [' in lines:     # refresh: drop the old block
        a = lines.index('"latezones": ['); b = lines.index('],', a) if '],' in lines[a:] else lines.index(']', a)
        del lines[a:b + 1]
    end = len(lines) - 1
    while lines[end].strip() != '}': end -= 1
    if not lines[end - 1].rstrip().endswith(','): lines[end - 1] = lines[end - 1].rstrip() + ','
    block = ['"latezones": ['] + [' ' + json.dumps(r, ensure_ascii=False, separators=(',', ':')) + ',' for r in ROWS]
    block[-1] = block[-1][:-1]
    block.append(']')
    lines[end:end] = block
    open(p, 'w', encoding='utf-8').write('\n'.join(lines))
    json.load(open(p, encoding='utf-8'))   # still valid
