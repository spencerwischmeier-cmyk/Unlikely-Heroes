# voice495 (2026-12-21): the flattest level 1 in-game lines, re-recorded with a direction taken from their moment.
# Same words, same voices (ids below / art/voice_pilot_id.txt), eleven_v3. New takes go in godot/audio/voice/v495/<id>.ogg
# and Snd.vpath plays them instead of the old file (`--no-voice495` = the old takes). Which lines and why:
# /mnt/project-files/manager/voice495/report.md.
#   python3 art/voice_voice495.py take 0 [ids]   # record take 0 (cached in V495_TMP, credits logged in ledger.tsv)
#   python3 art/voice_voice495.py put <take> <id>...   # level and install that take
import concurrent.futures as cf, json, os, re, subprocess, sys, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice/v495'
TMP = os.environ.get('V495_TMP', '/tmp/v495')
KEY = os.environ.get('ELEVEN_API_KEY', 'proxy-injected')
CAP = 1900   # credits for the whole piece
VOICES = {'dodger': 'g1ZuD53LC44Pa8ZFcL0Z', 'grudd': 'NF7LV4rCKgbIYMOHbeW2', 'gizmart': 'bmTeskcAVHBJRc51mLNh',
          'mabbet': 'rXAPoGMySNinm42lNJ5R', 'vesk': open(f'{ROOT}/art/voice_pilot_id.txt').read().strip()}
HELMET = ('highpass=f=150,lowpass=f=6500,equalizer=f=1200:t=q:w=1.0:g=2.5,'
          'aecho=0.9:0.45:7|13:0.16|0.08')   # art/voice_pilot.py: baked into every hero line

LINES = {
    # hull nearly gone mid-fight: real worry under the joke
    'dodger_low_1': ('dodger', "[alarmed, shouting] Vesk! Your hull is held together by spite!"),
    'dodger_low_2': ('dodger', "[panicking, rushed] We are VERY low on hull! [nervous laugh] Like, worryingly!"),
    'dodger_low_3': ('dodger', "[scared, shouting] Grab a green cell! Before I have to write your eulogy!"),
    'l61_worry_1_1': ('dodger', "[frightened, shouting] Vesk, you're HURTING! [pleading] Back off and breathe!"),
    # first sight of the enemy that shrugs off bolts
    'dodger_platedFirst_1': ('dodger', "[alarmed, high-pitched] Plated one! Bolts just bounce off! [shouting] Wrench it, or STOMP it!"),
    # Crane Bot: warnings to jump or move, the boss losing his temper, his fuse blowing
    'boss_slam': ('dodger', "[alarmed, high-pitched] Red ring! MOVE! Move, move!"),
    'dodger_quake_1': ('dodger', "[frantic, shouting] Jump! JUMP!"),
    'dodger_deck_2': ('dodger', "[shouting, frantic] The floor is LIVE! Get up HIGH!"),
    'bp_grudd_overtime': ('grudd', "[enraged, bellowing] UNIT SEVEN! You're on OVERTIME! [screaming] PUT THE WHOLE DECK ON THE MAINS!"),
    'dodger_drained_1': ('dodger', "[thrilled, shouting] Fuse is out! NOW!"),
    # Crew Chief stunned, then beaten
    'dodger_dazedFirst_1': ('dodger', "[laughing] Ha! Bulldozed a railing! [excited, high-pitched] Hit him while he's seeing stars!"),
    'dodger_down_1': ('dodger', "[laughing, thrilled] Crew's scattering!"),
    # fight starts and the banter over a fight
    'dodger_spawn_2': ('dodger', "[startled, high-pitched] Incoming bots! [sing-song] Try to look busy!"),
    'dodger_spawn_4': ('dodger', "[alert, shouting] Rust buckets at twelve o'clock! [nervous] Also two, four and NINE."),
    'dodger_spawn_5': ('dodger', "[shouting, chipper] Bots inbound! [cheeky] I'll supervise!"),
    'dodger_taunt_4': ('dodger', "[taunting, loud] I've seen scarier VENDING machines! [giggles] Actually, I know one."),
    'dodger_hurt_3': ('dodger', "[worried, high-pitched] Maybe try being somewhere else when they SHOOT!"),
    'dodger_air_1': ('dodger', "[cheering] MIDAIR! [teasing] Show-off!"),
    'dodger_rate_5': ('dodger', "[impressed] Okay, that was an EIGHT! [teasing] Don't let it go to your head."),
    # a rail about to end under his feet
    'ws_twin_1': ('dodger', "[shouting, alarmed] That near line's SNAPPED! Hop to the other one before you run out of rail!"),
    # story walk: the stakes, then the way on; a pretty place with a sting
    'sky_plaza_turbines_1': ('dodger', "[dismayed] The dock turbines are dead. No wind, no cargo lift. [brightening] The docks are east!"),
    'gardens_intro': ('dodger', "[charmed] Roof gardens! Pretty flowers, [wary] angry bots. [quick] Watch your step!"),
    # shopkeepers: a showman and a gossip
    'gizmart_hello_3': ('gizmart', "[gleeful showman] Back AGAIN? [smug, delighted] I KNEW you couldn't resist my selection!"),
    'gizmart_restock_2': ('gizmart', "[shouting like a market barker] NEW shelves! NEW deals! [excited] Take a peek, valued customer!"),
    'gizmart_poor_1': ('gizmart', "[gasps, theatrical] Oooh! Not enough sprockets! [excited, fast] Go smash some bots and come back!"),
    'mabbet_nag_1': ('mabbet', "[exasperated, calling out] Still more o' them peepers about, love!"),
    # Vesk in a fight: out of ammo, hit, fired up, burnt fingers
    'vesk_empty_2': ('vesk', "[frustrated growl] EMPTY! [yelling across a battlefield] Somebody find me a crate!"),
    'vesk_hurt_3': ('vesk', "[hit, outraged] RUDE!"),
    'vesk_kill_7': ('vesk', "[shouting, fired up] WHO'S NEXT?!"),
    'vesk_overheat_2': ('vesk', "[pained hiss, annoyed] Gotta let it cool!"),
}

def spent():
    p = f'{TMP}/ledger.tsv'
    return sum(int(l.split('\t')[2]) for l in open(p)) if os.path.exists(p) else 0

def take(lid, k):
    who, text = LINES[lid]
    mp3 = f'{TMP}/{lid}__{k}.mp3'
    if os.path.exists(mp3): return lid, 0
    if spent() + len(text) // 2 > CAP: return lid, -1   # eleven_v3 costs half a credit a letter
    body = json.dumps({'text': text, 'model_id': 'eleven_v3', 'voice_settings': {
        'stability': 0.0, 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
    r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICES[who]}?output_format=mp3_44100_128',
                               data=body, headers={'Content-Type': 'application/json', 'xi-api-key': KEY})
    a = urllib.request.urlopen(r, timeout=180)
    cost = int(a.headers.get('character-cost') or len(text))
    open(mp3, 'wb').write(a.read())
    open(f'{TMP}/ledger.tsv', 'a').write(f'{lid}\t{k}\t{cost}\n')
    return lid, cost

def measure(path):
    e = subprocess.run(['ffmpeg', '-nostats', '-hide_banner', '-i', path, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                       capture_output=True, text=True).stderr
    e = e[e.rindex('Integrated loudness'):]
    return float(re.search(r'I:\s*(-?[\d.]+)', e)[1]), float(re.search(r'Peak:\s*(-?[\d.]+)', e)[1])

def put(lid, k, out=OUT):
    os.makedirs(out, exist_ok=True)
    who = LINES[lid][0]
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    fx = {'vesk': ',' + HELMET,
          'grudd': ',highpass=f=300,lowpass=f=4200,acrusher=bits=11:mix=0.25,aecho=0.8:0.5:60:0.25'}.get(who, '')
    wav = f'{TMP}/{lid}.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'{TMP}/{lid}__{k}.mp3', '-af', trim + fx, '-ac', '1', '-ar', '44100', wav], check=True)
    # -17 LUFS like the cast's other files; a limiter (not a lower level) takes the peaks of a shout
    lufs, _ = measure(wav)
    for _ in range(3):
        ogg = f'{out}/{lid}.ogg'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af',
                        f'volume={-17.0 - lufs:.2f}dB,alimiter=limit=0.84:level=false', '-ar', '44100', '-ac', '1',
                        '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
        got, pk = measure(ogg)
        if abs(got + 17.0) < 0.3: break
        lufs += got + 17.0
    return got, pk

if __name__ == '__main__':
    os.makedirs(TMP, exist_ok=True)
    cmd, k, ids = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    if cmd == 'take':
        with cf.ThreadPoolExecutor(3) as ex:
            for lid, c in ex.map(lambda i: take(i, k), ids or list(LINES)): print(lid, 'over the cap' if c < 0 else c)
        print('spent', spent())
    else:
        for lid in ids: print(lid, put(lid, k))
