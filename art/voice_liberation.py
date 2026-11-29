# Grateful citizens in liberated areas (systems/liberation.gd): short thanks when Vesk walks by, and one tip line
# per area (a hint about a secret or side job there). Same four citizen voices as art/voice_panic.py and
# art/voice_crowd_react.py (ElevenLabs premades, not the main cast), eleven_v3 audio tags ->
# godot/audio/voice/lib_<who>_thanks_<n>.ogg and lib_<who>_tip_<area>.ogg, levelled to about -15 LUFS like the
# other crowd lines. The texts (tags included) go in audio/voice/script.json "liberation" for the subtitles.
#   python3 art/voice_liberation.py
import json, os, re, subprocess, urllib.request, concurrent.futures as cf
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')
TMP = '/tmp/claude-0/el/liberation'
os.makedirs(TMP, exist_ok=True)
VOICE = {'frog': 'HIGUfNOdjuWQwwapnTRW', 'bird': 'pFZP5JQG7iQjIQuC4Bku', 'mole': 'pqHfZKP75CvOlQylNhV4',
         'goat': 'TX3LPaxmHKxFdv7VOQHJ'}
WHO = {'frog': 'dockhand', 'bird': 'traveller', 'mole': 'shopkeeper', 'goat': 'tourist'}
LINES = [
 ('lib_frog_thanks_1', 'frog', "[grinning] Nice work, Vesk!"),
 ('lib_frog_thanks_2', 'frog', "[laughing] Ha! Who's scared now, bots?"),
 ('lib_bird_thanks_1', 'bird', "[warmly] Oh, thank you, dear!"),
 ('lib_bird_thanks_2', 'bird', "[delighted] Our hero! With a wrench!"),
 ('lib_mole_thanks_1', 'mole', "[happy] Shop's open again!"),
 ('lib_mole_thanks_2', 'mole', "[cheerful] Bless your greasy paws!"),
 ('lib_goat_thanks_1', 'goat', "[excited] Dude! You rock!"),
 ('lib_goat_thanks_2', 'goat', "[stoked] Can I get a selfie later?"),
 ('lib_goat_tip_junkyard', 'goat', "[grateful] Thanks, dude! Psst, the Sorting Works: slam all five stamps before the horn!"),
 ('lib_bird_tip_plaza', 'bird', "[relieved] Bless you! Ride the twin cables south. When one snaps, hop across!"),
 ('lib_frog_tip_docks', 'frog', "[gruff, grateful] Owe ya one. There's a lucky washer on that hangin' box by Pier B."),
 ('lib_mole_tip_terrace', 'mole', "[warm] You saved my shop! Here. Peek in the gull's nest above the top tier. Shiny!"),
 ('lib_goat_tip_gardens', 'goat', "[excited] Dude, race the parcel drone from here to the Mast. Beat it, get paid!"),
 ('lib_bird_tip_mast', 'bird', "[conspiratorial] That chimney by the north deck? Kick wall to wall, right up!"),
]

def gen(name, who, text):
    mp3 = f'{TMP}/{name}.mp3'
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'model_id': 'eleven_v3', 'voice_settings': {'stability': 0.5}}).encode()
        r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICE[who]}?output_format=mp3_44100_128',
                                   data=body, headers={'Content-Type': 'application/json', 'xi-api-key': 'dummy'})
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

def script_json():
    # the "liberation" list of script.json ([id, speaker, tagged text], one row a line), added at the end
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    txt = re.sub(r',\n"liberation": \[\n(?: \[.*\],?\n)*\]', '', txt)   # drop an older copy
    rows = ',\n'.join(' ' + json.dumps([n, WHO[w], t], ensure_ascii=False, separators=(',', ':')) for n, w, t in LINES)
    end = txt.rstrip().rindex('}')
    txt = txt[:end].rstrip() + ',\n"liberation": [\n' + rows + '\n]\n}\n'
    json.loads(txt)   # still valid
    open(sj, 'w').write(txt)

if __name__ == '__main__':
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen, *j) for j in LINES]):
            try: print(*f.result(), flush=True)
            except Exception as e: print('ERR', e, flush=True)
    script_json()
