# voice496 (2026-12-21): the flattest citizen shouts and Crew Chief orders of level 1, re-recorded with a direction
# taken from their moment (voice495 did the cast). Same words, same voices (art/voice_panic.py, art/voice_chief.py),
# eleven_v3 -> godot/audio/voice/v496/<id>.ogg, played instead of the old file unless `--no-voice496`. Each new file is
# levelled to the old file's loudness plus its vo282 trim. Report: /mnt/project-files/manager/voice496/report.md.
#   python3 art/voice_voice496.py take 0 [ids]         # record take 0 (cached in V496_TMP, credits in ledger.tsv)
#   python3 art/voice_voice496.py put <take> <id>...   # level and install that take
import concurrent.futures as cf, json, os, re, subprocess, sys, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICE_DIR = f'{ROOT}/godot/audio/voice'
OUT = f'{VOICE_DIR}/v496'
TMP = os.environ.get('V496_TMP', '/tmp/v496')
KEY = os.environ.get('ELEVEN_API_KEY', 'proxy-injected')
CAP = 1800   # credits for the whole piece
VOICES = {'frog': 'HIGUfNOdjuWQwwapnTRW', 'bird': 'pFZP5JQG7iQjIQuC4Bku', 'mole': 'pqHfZKP75CvOlQylNhV4',
          'goat': 'TX3LPaxmHKxFdv7VOQHJ', 'chief': '17emZEdpFxzVxRKIMpMN'}
MEGAPHONE = ('highpass=f=420,lowpass=f=3600,acompressor=threshold=-18dB:ratio=6:attack=3:release=60,volume=6dB,'
             'alimiter=limit=0.7,aecho=0.8:0.5:18:0.18')   # art/voice_chief.py
TRIMS = json.load(open(f'{ROOT}/godot/scripts/level/vo282/vo282_gains.json'))

LINES = {
    # the shopkeeper mole: a yelp, a scare, a cheer, joy at seeing the mechanic
    'panic_mole_whoa_1': ('mole', "[startled, high-pitched] WHOA there!"),
    'panic_mole_6': ('mole', "[frightened yelp, voice cracking] YEEP!"),
    'panic_mole_gasp_2': ('mole', "[gasps, frightened, high-pitched] Oh no, OH NO!"),
    'panic_mole_cheer_3': ('mole', "[cheering, overjoyed] THAT'S the stuff!"),
    'panic_mole_5': ('mole', "[crying out with joy, high-pitched] Oh thank goodness! It's the mechanic!"),
    'panic_mole_whoa_2': ('mole', "[amazed, high-pitched] Would you LOOK at that!"),
    # the dockhand frog
    'panic_frog_whoa_1': ('frog', "[amazed, shouting] WHOAAA!"),
    'panic_frog_gasp_2': ('frog', "[startled, yelping] WHOA-HO!"),
    'lib_frog_thanks_1': ('frog', "[laughing, delighted] Nice WORK, Vesk!"),
    'lib_frog_thanks_2': ('frog', "[laughing, shouting] HA! Who's scared NOW, bots?"),
    'panic_frog_3': ('frog', "[panicked, shouting] Outta the way! OUTTA THE WAY!"),
    # the tourist goat
    'panic_goat_whoa_2': ('goat', "[cheering, high-pitched] SICK MOVES!"),
    'panic_goat_6': ('goat', "[screaming in terror] AAAAAH!"),
    'panic_goat_gasp_1': ('goat', "[loud frightened gasp] AAH!"),
    'panic_goat_cheer_1': ('goat', "[screaming, cheering] WOOOO! YEAH!"),
    'lib_goat_thanks_2': ('goat', "[starstruck, high-pitched] Can I get a SELFIE later?"),
    'lib_goat_tip_junkyard': ('goat', "[shouting, stoked] THANKS, dude! [excited, fast] Psst, the Sorting Works: slam all five stamps before the HORN!"),
    # the traveller heron
    'panic_bird_cheer_2': ('bird', "[overjoyed, high-pitched] Oh, SPLENDID!"),
    'panic_bird_cheer_3': ('bird', "[cheering, overjoyed] HOORAY!"),
    'lib_bird_tip_mast': ('bird', "[gossiping, thrilled] That chimney by the north deck? [excited] Kick wall to wall, right UP!"),
    # the Crew Chief's megaphone, giving orders mid-fight
    'chief_line_1': ('chief', "[shouting] HOLD THE LINE!"),
    'chief_line_2': ('chief', "[shouting, furious] NOBODY! GETS! PAST!"),
    'chief_rally_2': ('chief', "[shouting] Rally up, crew!"),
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
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    fx = ',' + MEGAPHONE if LINES[lid][0] == 'chief' else ''
    wav, ogg = f'{TMP}/{lid}.wav', f'{out}/{lid}.ogg'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'{TMP}/{lid}__{k}.mp3', '-af', trim + fx, '-ac', '1', '-ar', '44100', wav], check=True)
    target = measure(f'{VOICE_DIR}/{lid}.ogg')[0] + TRIMS.get(lid, 0.0)
    lufs = measure(wav)[0]
    for _ in range(4):
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af',
                        f'volume={target - lufs:.2f}dB,alimiter=limit=0.84:level=false', '-ar', '44100', '-ac', '1',
                        '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
        got, pk = measure(ogg)
        if abs(got - target) < 0.3: break
        lufs += got - target
    return round(target, 1), got, pk

if __name__ == '__main__':
    os.makedirs(TMP, exist_ok=True)
    cmd, k, ids = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
    if cmd == 'take':
        with cf.ThreadPoolExecutor(3) as ex:
            for lid, c in ex.map(lambda i: take(i, k), ids or list(LINES)): print(lid, 'over the cap' if c < 0 else c)
        print('spent', spent())
    else:
        for lid in ids: print(lid, put(lid, k))
