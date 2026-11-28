# Citizens' short reactions (systems/crowd_audio.gd): gasps when a bot blows up near them, "whoa!" when Vesk
# zooms past, cheers when he clears a fight nearby. Same four citizen voices as art/voice_panic.py (ElevenLabs
# premades, not the main cast), eleven_v3 audio tags -> godot/audio/voice/panic_<who>_<kind>_<n>.ogg,
# levelled to about -15 LUFS like the panic barks.
#   python3 art/voice_crowd_react.py
import json, os, subprocess, urllib.request, concurrent.futures as cf
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')
TMP = '/tmp/claude-0/el/crowd_react'
os.makedirs(TMP, exist_ok=True)
VOICE = {'frog': 'HIGUfNOdjuWQwwapnTRW', 'bird': 'pFZP5JQG7iQjIQuC4Bku', 'mole': 'pqHfZKP75CvOlQylNhV4',
         'goat': 'TX3LPaxmHKxFdv7VOQHJ'}
L = {
 'frog': {'gasp': ["[gasps sharply] Hhh!", "[startled] Whoa-ho!"],
          'whoa': ["[impressed] Whoaaa!", "[amazed] Did you see that?!"],
          'cheer': ["[cheering] Yeah! Get 'em!", "[whooping] Woo-hoo!", "[laughing, cheering] Ha! Scrap 'em all!"]},
 'bird': {'gasp': ["[gasps] Oh my!", "[shocked gasp] Goodness!"],
          'whoa': ["[impressed] Ooooh!", "[breathless] My word!"],
          'cheer': ["[cheering] Bravo! Bravo!", "[delighted] Oh, splendid!", "[clapping, happy] Hooray!"]},
 'mole': {'gasp': ["[yelps] Eep!", "[gasps] Oh no, oh no!"],
          'whoa': ["[surprised] Whoa there!", "[amazed] Would you look at that!"],
          'cheer': ["[cheering] Hooray for the mechanic!", "[relieved laugh] Ha ha! Yes!", "[happy] That's the stuff!"]},
 'goat': {'gasp': ["[gasps loudly] Aah!", "[startled] Yikes!"],
          'whoa': ["[excited] Whoa, dude!", "[impressed] Sick moves!"],
          'cheer': ["[cheering] Woooo! Yeah!", "[excited] Best! Vacation! Ever!", "[whooping] Encore! Encore!"]},
}

def gen(who, kind, i):
    text = L[who][kind][i]
    name = f'panic_{who}_{kind}_{i + 1}'
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'model_id': 'eleven_v3', 'voice_settings': {'stability': 0.0}}).encode()
        r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE[who]}?output_format=mp3_44100_128',
                                   data=body, headers={'Content-Type': 'application/json'})
        open(mp3, 'wb').write(urllib.request.urlopen(r, timeout=180).read())
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-15.0 - li, -1.0 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '4',
                    os.path.abspath(f'{OUT}/{name}.ogg')], check=True)
    os.remove(wav)
    return name, f'in={li:.1f} gain={gain:.1f}'

if __name__ == '__main__':
    jobs = [(w, k, i) for w in L for k in L[w] for i in range(len(L[w][k]))]
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen, *j) for j in jobs]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
