# roam495: the Skyharbor Authority announcer once the city is free (ElevenLabs eleven_v3) -> godot/audio/voice/free_pa_<n>.ogg
#   python3 art/voice_roam495.py          (ELEVENLABS_API_KEY, or a proxy that adds the key; same voice as voice_panic.py's "pa")
# The spoken text (subtitles) is LINES in godot/scripts/level/roam495/roam495.gd: keep the two in step.
import json, os, subprocess, urllib.request
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')
TMP = '/tmp/roam495_voice'
VOICE = 'onwK4e9ZLuTAKqWW03F9'
L = ["[calm] Attention, Skyharbor. The emergency is over. You may now stop screaming. [pause] Sir. You may stop now.",
     "[calm] All evacuation flights are now arrivals. Welcome home. If your luggage is growling, it is not your luggage.",
     "[calm] Foreman Grudd's parking permit has been revoked. His crane has also been [pause] unparked.",
     "[calm] The Skyharbor Authority thanks the mechanic in the round helmet. A plaque has been requested. A small one.",
     "[calm] Lost property now holds four hundred suitcases, nine hats, and one gentleman. Please collect your gentleman.",
     "[calm] Toasters are now considered safe. [pause] Kettles remain under observation.",
     "[calm] Lucky washers are still missing all over the city. Finders keepers. We have stopped counting.",
     "[calm, impressed] A special announcement. Every washer, every job, every corner of Skyharbor. Done. [pause] The Authority would like a nap."]

def lufs(p):
    r = subprocess.run(['ffmpeg', '-hide_banner', '-i', p, '-af', 'ebur128', '-f', 'null', '-'], capture_output=True, text=True).stderr
    return float(r.rsplit('I:', 1)[1].split('LUFS')[0])

if __name__ == '__main__':
    os.makedirs(TMP, exist_ok=True)
    old = [lufs(f'{OUT}/panic_pa_{i}.ogg') for i in range(1, 7)]
    target = sum(old) / len(old)
    print('old PA lines %.1f LUFS' % target)
    for i, text in enumerate(L, 1):
        mp3 = f'{TMP}/free_pa_{i}.mp3'
        if not os.path.exists(mp3):
            body = json.dumps({'text': text, 'model_id': 'eleven_v3', 'voice_settings': {'stability': 0.5}}).encode()
            r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=mp3_44100_128', data=body,
                                       headers={'Content-Type': 'application/json', 'xi-api-key': os.environ.get('ELEVENLABS_API_KEY', 'x')})
            data = urllib.request.urlopen(r, timeout=180).read()
            open(mp3, 'wb').write(data)
        trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
        wav = f'{TMP}/{i}.wav'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', wav], check=True)
        g = target - lufs(wav)
        ogg = f'{OUT}/free_pa_{i}.ogg'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={g:.2f}dB,alimiter=limit=0.89:level=false', '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
        print(f'free_pa_{i} gain {g:+.1f} -> {lufs(ogg):.1f} LUFS')
