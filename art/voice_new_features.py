# Voice for the 2026-11-29 features: Dodger's Patch Drone callouts (systems/dodger.gd CALLS "patch_seen"), the side
# jobs' first-time lines (systems/side_jobs.gd LINES) and Mabbet the mole stallkeeper (an original designed voice,
# "UH Mabbet", id in /mnt/project-files/audio/voice_ids.json). The Grudd Express courier drone uses a library robot
# voice through a little radio band-pass. ElevenLabs eleven_v3 TTS with audio tags -> godot/audio/voice/<who>_<kind>_<n>.ogg
# levelled like the other barks (about -17 LUFS, mono, vorbis q5); the texts go in audio/voice/script.json.
#   python3 art/voice_new_features.py
import json, os, subprocess, urllib.request
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'audio', 'voice')
TMP = '/tmp/claude-0/el/new_voice'
os.makedirs(TMP, exist_ok=True)
VOICES = {'dodger': 'g1ZuD53LC44Pa8ZFcL0Z', 'vesk': '9XZK0IYa8gELFK0AzC6B', 'mabbet': 'rXAPoGMySNinm42lNJ5R',
          'courier': 'MwQXU20wCONBtEfjFukj'}   # courier: library "Adam - Robotic, Smooth and Calm"
RADIO = 'highpass=f=300,lowpass=f=4200,acompressor=threshold=-18dB:ratio=4:attack=3:release=60,aecho=0.8:0.4:12:0.15'
L = {
 'dodger': {
  'patchFirst': ["[alarmed] Patch Drone! It's taping that bot back together. Swat the drone first!"],
  'patch': ["[urgent] Patcher! Get the little one!", "[shouting] Cut the tape!", "[alarmed] Medic bot! Hit it first!"],
  'jobSprint': ["[excited] A starter's pad! Hop on and we race the overhead cable to the plaza. Dash on the line to go faster!"],
  'jobGallery': ["[delighted] A pop-up gallery! Cardboard Grudds. [mischievous] Stand on the pad and knock 'em flat before they duck."],
 },
 'vesk': {
  'jobStamps': ["[gruff, interested] Press stamps. [thoughtful] Bet they'd go off with a proper slam from up high. Five of 'em, before the horn."],
 },
 'mabbet': {
  'cams': ["[calling out, cheeky] Oi, big fella! Grudd's bolted snoop-cams all over my plaza. [indignant] Six of 'em! Smash the lot and I'll make it worth your while."],
  'camsDone': ["[cackling with delight] That's the lot! Grudd's blind as a brick now. Here, take these, and this lucky washer I found in the till."],
  'smash': ["[cackles] Ha! That's one less peeper!", "[delighted] Smashin'! Literally!", "[cheering] Go on, love, give it what for!"],
  'nag': ["[grumbling] Still more o' them peepers about, love.", "[suspicious, muttering] I can feel 'em watchin' me till."],
  'bye': ["[warmly] Mind how you go, sweetheart!", "[cheerful] Ta-ra, big fella! Come back when you're passing."],
 },
 'courier': {
  'hello': ["GRUDD EXPRESS. PARCEL FOR THE SIGNAL MAST. NOBODY BEATS GRUDD EXPRESS. STEP ON THE PAD IF YOU DISAGREE."],
  'win': ["DELIVERED. ON TIME. AS ALWAYS."],
  'lose': ["[glitching] PARCEL... LATE? THIS IS... NOT IN MY PROGRAMMING."],
 },
}
COST = f'{TMP}/cost.json'

def gen(who, kind, i):
    text = L[who][kind][i]
    name = f'{who}_{kind}_{i + 1}'
    mp3 = f'{TMP}/{name}.mp3'
    cost = 0
    if not os.path.exists(mp3):
        body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                           'voice_settings': {'stability': 0.5, 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
        r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICES[who]}?output_format=mp3_44100_128',
                                   data=body, headers={'Content-Type': 'application/json', 'xi-api-key': 'x'})
        with urllib.request.urlopen(r, timeout=180) as resp:
            open(mp3, 'wb').write(resp.read()); cost = int(resp.headers.get('character-cost') or 0)
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    if who == 'courier': trim += ',' + RADIO
    wav = f'{TMP}/{name}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(-17.0 - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '5',
                    '-map_metadata', '-1', os.path.abspath(f'{OUT}/{name}.ogg')], check=True)
    return name, f'in={li:.1f} gain={gain:.1f}', cost

def script_json():
    """add (or refresh) the kinds in script.json, keeping its one-kind-per-line layout; new blocks go at the end"""
    p = f'{OUT}/script.json'
    lines = open(p, encoding='utf-8').read().rstrip('\n').split('\n')
    for who, kinds in L.items():
        if f'"{who}": {{' not in lines:
            # a new block before the closing brace
            assert lines[-1] == '}'
            if lines[-2] == '}': lines[-2] = '},'
            lines[-1:-1] = [f'"{who}": {{', '}']
        a = lines.index(f'"{who}": {{')
        b = next(j for j in range(a + 1, len(lines)) if lines[j] in ('}', '},'))
        block = [l for l in lines[a + 1:b] if not any(l.startswith(f' "{k}": ') for k in kinds)]
        if block and not block[-1].endswith(','): block[-1] += ','
        add = [f' "{k}": {json.dumps(v, ensure_ascii=False)},' for k, v in kinds.items()]
        add[-1] = add[-1][:-1]
        lines[a + 1:b] = block + add
    open(p, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    json.load(open(p, encoding='utf-8'))   # still valid

if __name__ == '__main__':
    import concurrent.futures as cf
    log = json.load(open(COST)) if os.path.exists(COST) else {}
    jobs = [(w, k, i) for w in L for k in L[w] for i in range(len(L[w][k]))]
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen, *j) for j in jobs]):
            try:
                n, info, c = f.result(); print(n, info, f'cost={c}', flush=True)
                if c: log[n] = c
            except Exception as e: print('ERR', e, flush=True)
    json.dump(log, open(COST, 'w'), indent=1)
    print('credits spent on voice so far:', sum(log.values()))
    script_json()
