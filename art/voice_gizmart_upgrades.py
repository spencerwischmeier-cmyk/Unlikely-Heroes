# Gizmart's upgrade lines (systems/upgrades.gd, systems/gizmart.gd): barks "gizmart_upgrade_<n>" when Vesk
# buys an upgrade and "gizmart_restock_<n>" when a kiosk has new stock since the last visit.
#   voice: ElevenLabs eleven_v3 with audio tags, the Gizmart voice (/mnt/project-files/audio/voice_ids.json),
#          levelled like his other barks (-16 LUFS, mono, vorbis q5) -> godot/audio/voice/;
#          texts (tags included) go in audio/voice/script.json "gizmart".
#   python3 art/voice_gizmart_upgrades.py
import json, os, subprocess, urllib.request
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio')
OUT = os.path.join(ROOT, 'voice')
TMP = '/tmp/claude-0/el/gizmart_upgrades'
os.makedirs(TMP, exist_ok=True)
VOICE = 'bmTeskcAVHBJRc51mLNh'   # Gizmart
L = {
 'upgrade': ["[delighted] Ooh, an upgrade! Installed with only minimal sparking!",
             "[proud] Bolted on and good as new! Well, good as slightly used!",
             "[fast salesman patter] A better you, for only all of your sprockets!"],
 'restock': ["[excited] Fresh stock, just in! Gizmart restocks faster than Grudd breaks things!",
             "[cheerful] New shelves, new deals! Take a peek, valued customer!"],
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

def gen(kind, i):
    name = f'gizmart_{kind}_{i + 1}'
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        open(mp3, 'wb').write(post(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=mp3_44100_128',
            {'text': L[kind][i], 'model_id': 'eleven_v3', 'voice_settings': {'stability': 0.5, 'similarity_boost': 0.8, 'use_speaker_boost': True}}))
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    return name, level(wav, f'{OUT}/{name}.ogg', -16.0)

if __name__ == '__main__':
    for k in L:
        for i in range(len(L[k])): print(*gen(k, i))
    # add the sets to the "gizmart" block in place (the file keeps its one-row-per-line layout)
    sp = os.path.join(OUT, 'script.json')
    s = open(sp).read()
    for k in L:
        if f' "{k}": [' in s[s.index('"gizmart": {'):]: continue
        i = s.index('"gizmart": {'); j = s.index('\n}', i)
        s = s[:j] + ',\n "%s": %s' % (k, json.dumps(L[k], ensure_ascii=False)) + s[j:]
    json.loads(s)
    open(sp, 'w').write(s)
    print('script.json updated')
