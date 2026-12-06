# In-play dialogue for level 1 (systems/lines61.gd; flag --no-lines61): Vesk and Dodger trade short lines during play
# (area arrivals, idle banter, kill-streak quips, near-death worry, finds, the living world, first use of each move,
# fight starts and ends). ElevenLabs eleven_v3 with audio tags, the same cast voices and settings as voice_banter.py,
# -> godot/audio/voice/l61_<cat>_<n>.ogg, levelled to match the existing barks (Vesk about -18.7 LUFS, Dodger about
# -17.5, peaks under -1.3 dBFS, mono vorbis q5). Every take is checked with Scribe; a take that doesn't match is
# recorded again (one retry only, to spare credits). Also writes the subtitle rows into script.json ("lines61") and
# godot/audio/voice/lines61.json (category -> list of exchanges -> line ids) that the game reads.
#   python3 art/voice_lines61.py            # everything missing
#   python3 art/voice_lines61.py --chars    # just count the characters
import json, os, re, subprocess, sys, difflib, urllib.request, concurrent.futures as cf
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice'
TMP = '/tmp/claude-0/el/lines61'
os.makedirs(TMP, exist_ok=True)
VOICES = {'vesk': '9XZK0IYa8gELFK0AzC6B', 'dodger': 'g1ZuD53LC44Pa8ZFcL0Z'}
STAB = {'vesk': 0.0, 'dodger': 0.5}
TARGET = {'vesk': -18.7, 'dodger': -17.5}
D, V = 'dodger', 'vesk'

# category -> list of exchanges (a list of (speaker, tagged line), spoken in order)
EX = {
 # first time Vesk settles into an area (once per save); key suffix = area (audio_director area names)
 'arrive_plaza': [[(D, "[delighted] Dock Plaza! Fountain, stalls, and a clock that's mostly on time."), (V, "[dry] Mostly. Don't set anything by it.")]],
 'arrive_terrace': [[(V, "[grumbling] Market Terrace. Every staircase has a vendor on it."), (D, "[cheerful] Free samples, probably!")]],
 'arrive_gardens': [[(D, "[awed] Roof gardens! Real grass, on a roof, in the sky."), (V, "[gruff, soft] Don't step on anything that's trying to grow.")]],
 'arrive_docks': [[(D, "[excited] Cargo Docks! I can smell the rust from here."), (V, "[wry] That's not rust. That's honest work.")]],
 'arrive_mast': [[(V, "[winded, sighing] Signal Mast. Always a lot of stairs with this one."), (D, "[teasing] Good thing you're built for it.")]],
 'arrive_yard': [[(D, "[hushed, uneasy] Crane Yard. It's very big. And very quiet."), (V, "[low, wary] Quiet never lasts. Stay close.")]],
 # a quiet stretch with nothing happening
 'idle': [
  [(D, "[bored, sing-song] Quiet day. Anyone need wrenching?"), (V, "[amused grumble] Don't tempt them.")],
  [(V, "[muttering, content] Peace and quiet. I could get used to this."), (D, "[teasing] You said that yesterday. Then the bots came.")],
  [(D, "[curious] Okay, serious question. If you could fix anything in the galaxy, what would it be?"), (V, "[thinking, flat] My knees."), (D, "[laughing] Knees! Noted. I'll send a memo!")],
  [(D, "[playful] I spy with my little sensor... something grumpy."), (V, "[flat] It's a lamppost."), (D, "[laughing] Nope! Guess again.")],
  [(V, "[gruff] Keep your sensors open. Grudd's bots don't knock."), (D, "[chipper] Sensors open, jokes loaded, ready!")],
  [(D, "[wistful] You know, this city's pretty when it isn't full of angry bots."), (V, "[dry] Give it time.")],
  [(D, "[proud] Fun fact! I've logged eleven percent of this trip as 'mostly fine'."), (V, "[dry] Eleven percent. Generous.")],
 ],
 # quiet stretch in a particular area (the living world: birds, vendors, airships, cranes)
 'idle_plaza': [
  [(D, "[gasps, delighted] Pigeons! They've got a whole tower to themselves."), (V, "[grumbling] They also have opinions about my head.")],
  [(D, "[sniffing] Somebody's frying something. Smells amazing."), (V, "[stomach rumble, grumbling] Focus.")],
 ],
 'idle_docks': [
  [(D, "[pointing, curious] An airship barge! Where do you think it's headed?"), (V, "[shrug, dry] Somewhere with a worse job than ours.")],
  [(V, "[approving] Good crane work. Slow, steady, no showing off."), (D, "[cheeky] Unlike some people.")],
 ],
 'idle_gardens': [
  [(D, "[delighted] Did you hear that? Real birds. Singing, on purpose!"), (V, "[soft, grudging] Nice, isn't it.")],
  [(D, "[whispering] A butterfly just landed on you."), (V, "[frozen, whispering] Don't. Move. [pause] Is it gone?")],
 ],
 'idle_terrace': [
  [(V, "[wary] Everyone here sells something. [pause] Nobody sells quiet."), (D, "[cheerful] Add it to the shopping list!")],
  [(D, "[eager] Can we stop for tea?"), (V, "[flat] No."), (D, "[sing-song] Later, then!")],
 ],
 'idle_mast': [[(D, "[awed] You can see forever up here."), (V, "[uneasy, dry] I'd rather see less. And be lower.")]],
 'idle_yard': [[(D, "[hushed] That crane up ahead is enormous."), (V, "[gruff] Big things fall hard. Don't stand under them.")]],
 'idle_junkyard': [[(D, "[amused] This is where you live? On purpose?"), (V, "[defensive] It has character. [pause] And a chair.")]],
 # a run of quick kills
 'streak': [
  [(D, "[whooping] Four, five, six! Somebody's on a roll!")],
  [(D, "[thrilled] Scrap everywhere! Do it again!")],
  [(D, "[gleeful] That's a streak! I'm keeping count!")],
  [(D, "[impressed] Okay, that was just showing off.")],
  [(V, "[satisfied grunt] Next.")],
  [(V, "[cheerfully gruff] Anyone else need adjusting?")],
  [(V, "[smug] That's what I call a tune-up.")],
 ],
 # hull low
 'worry': [
  [(D, "[worried] Vesk, you're hurting! Back off and breathe!")],
  [(D, "[anxious] That's a lot of dents! Find some cover!")],
  [(D, "[panicked, trying to stay calm] Okay okay, hull's low. Be careful!")],
 ],
 'worry_vesk': [
  [(V, "[grunting, strained] I've had worse. [grunts] Not much worse.")],
  [(V, "[pained] Ow. [muttering] Ow, ow, ow.")],
 ],
 'relief': [
  [(D, "[relieved] Phew. You're patched up. Try not to un-patch.")],
  [(V, "[exhale] Better. Don't tell anyone I said ow.")],
 ],
 # finds
 'collect_washer': [
  [(D, "[cheerful] Washer! Nice nab!")],
  [(V, "[grudging, pleased] Scrap hunting. Just like the old days.")],
  [(D, "[gleeful] Ooh, shiny! Keep going!")],
  [(V, "[satisfied grunt] Every bit counts.")],
 ],
 'collect_page': [[(D, "[excited] A page! Somebody tore that out of something."), (V, "[suspicious] Hang on to it.")]],
 # the living world: a Gizmart kiosk (the first visit has its own scene)
 'vendor': [
  [(D, "[bright, salesperson voice] Upgrades for the discerning hero! Right this way!"), (V, "[grumbling] Don't spend it all in one place.")],
  [(V, "[suspicious] Never trust a shop that smiles that much."), (D, "[cheeky] Never trust a mechanic who doesn't.")],
 ],
 # first use of a move (once per save)
 'move_dash': [[(D, "[cheering] There's the dash! Whoosh!"), (V, "[pleased grunt] Still got it.")]],
 'move_double': [[(D, "[laughing] Twice the jump, twice the fun!")]],
 'move_glide': [[(D, "[delighted] You're gliding! Flap your arms, it helps!"), (V, "[flat] It does not help.")]],
 'move_slam': [[(D, "[impressed] Ground pound! The floor never saw it coming."), (V, "[grinning grunt] The floor had it coming.")]],
 'move_swing': [[(D, "[whooping] Swinging! Like a very grumpy vine!")]],
 'move_finisher': [[(D, "[thrilled] Triple swing! That one had a spin on it!")]],
 # a fight starts / ends (not the story's own lines)
 'fight_start': [
  [(D, "[alert] Company's here! Bots incoming!")],
  [(D, "[tense, cheerful] Here they come. Try not to get dented.")],
  [(D, "[battle-ready] Bots at three o'clock! Probably!")],
  [(V, "[cracking knuckles, gruff] Right. Let's go to work.")],
  [(V, "[low growl] Grudd's sent more tin.")],
  [(V, "[sighs, hefting wrench] Fine. I was getting bored anyway.")],
 ],
 'fight_end': [
  [(V, "[sighs, satisfied] Done. Anybody else? [pause] Didn't think so.")],
  [(V, "[wiping hands] Another tidy job.")],
  [(D, "[cheering] Clean sweep! That's the way!"), (V, "[dry] Tell the scrap collectors it's their lucky day.")],
  [(D, "[teasing] You break 'em, I count 'em. Great team."), (V, "[gruff, fond] Keep counting.")],
 ],
}

def ids():
    out = {}
    for cat, exs in EX.items():
        out[cat] = [[(f'l61_{cat}_{i + 1}_{j + 1}', w, t) for j, (w, t) in enumerate(ex)] for i, ex in enumerate(exs)]
    return out

def strip(t): return re.sub(r'\[[^\]]*\]\s*', '', t).strip()
def words(t): return re.sub(r"[^a-z' ]", ' ', t.lower().replace('-', ' ')).split()

def tts(who, text, path):
    body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                       'voice_settings': {'stability': STAB[who], 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
    r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{VOICES[who]}?output_format=mp3_44100_128',
                               data=body, headers={'Content-Type': 'application/json', 'xi-api-key': 'dummy'})
    open(path, 'wb').write(urllib.request.urlopen(r, timeout=180).read())

def stt(path):
    bnd = 'bntr7c1'
    data = open(path, 'rb').read()
    body = (f'--{bnd}\r\nContent-Disposition: form-data; name="model_id"\r\n\r\nscribe_v1\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="language_code"\r\n\r\neng\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="tag_audio_events"\r\n\r\nfalse\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="file"; filename="a.mp3"\r\nContent-Type: audio/mpeg\r\n\r\n').encode() + data + f'\r\n--{bnd}--\r\n'.encode()
    r = urllib.request.Request('https://api.elevenlabs.io/v1/speech-to-text', data=body,
                               headers={'Content-Type': f'multipart/form-data; boundary={bnd}', 'xi-api-key': 'dummy'})
    return json.loads(urllib.request.urlopen(r, timeout=180).read()).get('text', '')

def level(who, mp3, ogg):
    trim = 'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse'
    wav = mp3[:-4] + '.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af', trim, '-ac', '1', '-ar', '44100', wav], check=True)
    st = subprocess.run(['ffmpeg', '-i', wav, '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True, text=True).stderr
    li = float(json.loads(st[st.rindex('{'):st.rindex('}') + 1])['input_i'])
    pk = subprocess.run(['ffmpeg', '-i', wav, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    peak = float(pk.split('max_volume: ')[1].split(' dB')[0])
    gain = min(TARGET[who] - li, -1.3 - peak)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
    os.remove(wav)

def line(lid, who, text):
    ogg = f'{OUT}/{lid}.ogg'
    if os.path.exists(ogg): return lid, 1.0, 'cached', 0
    best = None; chars = 0
    for k in range(2):
        mp3 = f'{TMP}/{lid}__{k}.mp3'
        if not os.path.exists(mp3): tts(who, text, mp3); chars += len(text)
        heard = stt(mp3)
        m = difflib.SequenceMatcher(None, words(strip(text)), words(heard)).ratio()
        if best is None or m > best[0]: best = (m, mp3, heard)
        if m >= 0.8: break
    level(who, best[1], ogg)
    return lid, best[0], best[2], chars

if __name__ == '__main__':
    tab = ids()
    flat = [(lid, w, t) for exs in tab.values() for ex in exs for lid, w, t in ex]
    print(len(flat), 'lines,', sum(len(t) for _, _, t in flat), 'characters (one take each)')
    if '--chars' in sys.argv: sys.exit()
    total = 0
    with cf.ThreadPoolExecutor(3) as ex:
        for f in cf.as_completed([ex.submit(line, *x) for x in flat]):
            try:
                lid, m, heard, c = f.result(); total += c
                print(f'{lid:28s} match {m:.2f} | {heard}', flush=True)
            except Exception as e: print('ERR', e, flush=True)
    print('characters billed this run:', total)
    # the manifest the game reads, and the subtitles
    man = {cat: [[lid for lid, _, _ in ex] for ex in exs] for cat, exs in tab.items()}
    open(f'{OUT}/lines61.json', 'w').write(json.dumps(man, indent=0) + '\n')
    sj = f'{OUT}/script.json'
    txt = open(sj).read()
    txt = re.sub(r'"lines61": \[\n(?: \[.*\],?\n)*\],\n', '', txt)
    rows = ',\n'.join(' ' + json.dumps([lid, w, t], ensure_ascii=False, separators=(',', ':')) for lid, w, t in flat)
    txt = txt.replace('\n"dodger": {', '\n"lines61": [\n' + rows + '\n],\n"dodger": {', 1)
    json.loads(txt)
    open(sj, 'w').write(txt)
