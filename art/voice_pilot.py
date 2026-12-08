# The masked dome-suit hero's voice (2026-12-08): every hero line re-recorded in "UH Pilot" (the Scrappy voice
# Spencer picked from /mnt/project-files/audio/pilot-voice/), into godot/audio/voice_pilot/<id>.ogg. snd.gd plays
# these instead of audio/voice/<id>.ogg while the dome hero is active (scripts/hero_pick.gd; --hero-vesk = Vesk).
#
# Direction: same character and story as before (retired junkyard mechanic, grumpy, dry, protective of Dodger,
# a buried past with Grudd), played by a quicker, scrappier, cockier voice. Every line was directed from where it
# sits in the story and the line before it (who is talking, what just happened, what is coming): jokes land fast
# with bite, the quiet beats (Dodger's eye, the foreman questions, the empty yard) stay small and slow, fights get
# breath and effort. Takes are picked like art/voice_vesk.py: transcript must match, then the most expressive
# (pitch movement + loudness range) wins; takes that drift far off the voice's usual pitch are dropped.
# The helmet colour (a light band-pass and a short inner-helmet reflection) is baked in, levelled to -17 LUFS.
#
#   python3 art/voice_pilot.py              # record + pick everything
#   python3 art/voice_pilot.py intro_06     # just these ids
#   TAKES=4 python3 art/voice_pilot.py
import json, os, re, subprocess, sys, difflib, urllib.request, concurrent.futures as cf, warnings
warnings.filterwarnings('ignore')
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f'{ROOT}/godot/audio/voice_pilot'
TMP = os.environ.get('PILOT_TMP', '/tmp/pilot_takes')
VOICE = os.environ.get('PILOT_VOICE', '')   # "UH Pilot" (saved from the Scrappy design); see VOICE_FILE
VOICE_FILE = f'{ROOT}/art/voice_pilot_id.txt'
TAKES = int(os.environ.get('TAKES', '3'))
KEY = os.environ.get('ELEVEN_API_KEY', 'proxy-injected')
HELMET = ('highpass=f=150,lowpass=f=6500,equalizer=f=1200:t=q:w=1.0:g=2.5,'
          'aecho=0.9:0.45:7|13:0.16|0.08')

LINES = {
    # ---- opening cutscene: lazy morning, then the chair gets eaten
    'intro_04': "[long, blissful exhale] Ahhh. [smug, settling in] Finally. [savoring it] Nothing left to fix.",
    'intro_06': "[groans] Dodger. [fast, irritated, like he's said it a hundred times] It's my day off. Every day is my day off. [snapping] That's what retired means!",
    'intro_11': "[scoffs, waving it off] Somebody else's problem.",
    'intro_13': "[long pause] ... [quietly furious, through clenched teeth] Fine. [low, building, cracking his neck] Let's go unplug it.",
    'cs_intro_sip': "[slurps, then a happy little hum] Mmm. [cozy, sing-song] Not too hot. Not too cold. [smug, content] Not too anything.",
    'cs_intro_gate_2': "[not looking up, bored, quick] Sign says closed.",
    'cs_intro_gate_4': "[loud slurp] [smug, satisfied] Same thing.",
    'cs_intro_chair': "[stunned silence] ... [very quiet, voice shaking with rage] That was a good chair.",
    'sky_intro_coffee_2': "[fast, irritated, insisting] No. I'm retired. [exasperated, pointing] The coffee maker is retired!",
    # ---- junkyard: getting going, Dodger stuck in the pile
    'sky_junk_found_2': "[sighs, unimpressed] You flew into the scrap pile. [annoyed] Again.",
    'sky_junk_bots_2': "[angry, protective, snarling] Nobody touches the fence!",
    'sky_dodger_up_2': "[cocky, rolling up his sleeves] Gate's open. Let's find whoever is broadcasting [annoyed] and tell them to stop.",
    'junkyard_heap_2': "[quick, firm, a little spooked] Then it stays buried.",
    'junkyard_summit_1': "[surprised] Huh. Nice view. [snorts] Still a dump. [proud, warm] My dump.",
    'junkyard_hull_2': "[flat, a little hurt] No.",
    'junkyard_crane_2': "[shrugs, matter-of-fact] It gets bored.",
    'junkyard_lookout_1': "[content sigh] My thinking spot. [firm, finger up] No talking.",
    'junkyard_statue_2': "[defensive, embarrassed, quick] It says approximate!",
    'junk_roof_vesk': "[mildly surprised] Huh. Somebody's stash. [sly, quiet] Finders keepers.",
    'junk_clank_vesk': "[cackles] Ha! [smug] Knew that thing still owed me.",
    'junk_reveal_2': "[squinting up, dry] Course it's on top of something tall.",
    # ---- docks and plaza
    'dock_intro_2': "[frustrated groan] I just wanted ONE quiet day!",
    'dock_clear_2': "[stern, wagging a finger] We are not shopping.",
    'sky_docks_clear_2': "[focused, quick, all business] Three turbines. Restart them and the lift runs again.",
    'sky_turbines_done_2': "[quiet, the cockiness gone] The turbine crew walked off mid-shift. Same minute as the toaster. [low, grim] Same signal.",
    'cargo_clear_2': "[sarcastic, deadpan] Of course it's up.",
    'depot_canyon_2': "[dark little laugh] Wouldn't be the worst thing that happened to me this week.",
    'depot_belt_2': "[exasperated] That belt runs away from the button. [sarcastic] Course it does.",
    'depot_button_1': "[pleased with himself] There. Line two runs uphill now. [cocky] Hop on.",
    'depot_berth_2': "[warning, eyes narrowed] Don't get ideas.",
    'skp_board_2': "[deadpan] Frame it.",
    'skp_cards_2': "[peeking, unimpressed] Four aces in that one. [dry] Somebody was cheating anyway.",
    'skp_radio_2': "[grudging] Leave it on. [muttering] Beats Grudd.",
    'pz_lookout_2': "[peering over the edge, dry] Great view. [nervous gulp] Long way down.",
    'pz_busker_2': "[smug little chuckle] Still got the touch.",
    'pz_scale_2': "[fast, defensive] It's the toolbelt!",
    'lk36_vault_1v': "[unbothered, shrugging] Not our money anyway.",
    # ---- story30: the city is being packed up
    's30_notice_2': "[dry, unimpressed] Foreman of what?",
    's30_haul_2': "[low, thinking it through] Nobody takes a city apart for fun. [grim] Somebody's building something.",
    's30_out_2': "[quiet, grim] So whatever he's building, it isn't here. [beat] And it's big.",
    # ---- terrace
    'terrace_tea_2': "[delighted, impressed] Finally! Somebody in this city with standards.",
    'terrace_perch_1': "[groans] Wind chimes. [sarcastic] Great. A headache, now in brass.",
    'tp_steamer_2': "[mouth full, happy] Mm. Hull's patched. [whispering, mouth full] Don't tell Auntie.",
    'tp_pepper_1': "[huge sneeze] [sniffs, annoyed] Who keeps pepper in a sack that big?",
    'tp_topiary_2': "[satisfied grunt] There. [proud] Now it's a duck.",
    # ---- mast
    'sky_mast_climb_2': "[groans, looking way up] Every time. [whiny, exasperated] Always up.",
    'sky_mast_pylon_2': "[sarcastic] Nobody guards the stairs anymore.",
    'sky_mast_gust_2': "[shouting over the wind, straining] I've been blown around by worse! [teasing] Mostly by you!",
    'sky_mast_dish_2': "[focused, eager] Aim it right and we'll hear where the signal comes from.",
    'mast_clear_2': "[frustrated] Relay's down. [slowing, worried] The signal is still coming from somewhere else.",
    # ---- Dodger's eye: a quiet, gentle beat (story: the blue-to-orange eye matters later)
    'sky_shard_3': "[slow, quiet, concerned] Your eye just went orange.",
    'sky_shard_5': "[thoughtful] One shard of a code. Nana Quill can read it. [determined] After the crane.",
    'sky_outro_eye_1': "[quiet, gentle, worried] Dodger. [softly] Your eye's doing the orange thing again.",
    'sky_outro_nana_2': "[suspicious, guarded] Who's asking?",
    'sky_outro_nana_5': "[rattled, suspicious] How did you get this frequency?",
    # ---- gardens
    'gardens_dome_2': "[sniffs, disgusted] Smells like wet socks and roses.",
    'gardens_tree_1': "[bewildered] A tree. Growing out of the sky. [giving up, sarcastic] Sure. Why not.",
    'gardens_zip_1': "[yelling, panicking] I am too old for vines!",
    # ---- Crane Yard approach
    'sky_yard_gate_clear_2': "[serious, low, uneasy] Stock up. Something big is moving in there.",
    'yard_intro_2': "[nervous, talking himself into it] Cranes do not look at people.",
    'yp_phone_2': "[dry, quick] Put it on Grudd's tab.",
    'yp_perch_2': "[dismissive, a little too fast] It's a crane. It points at everything.",
    'yp_clock_2': "[grumbling] Pays better than the junkyard.",
    'yp_unit_2': "[low, conspiratorial whisper] We never saw you.",
    # ---- the shift (Grudd's old work: he recognises the welds, and won't say why)
    'cs_sh_vesk_1': "[quiet, almost admiring, turning a plate over] Triple bead weld. [softer] Nobody welds like this anymore.",
    'cs_sh_vesk_2': "[long pause] ... [gruff, shutting it down] Like I said. Nobody.",
    'cs_sh_vesk_3': "[low, gruff, changing the subject] Ride home first. Questions later.",
    # ---- the broadcast: Grudd on the dish (Vesk knows more than he says)
    'cs_bc_vesk_1': "[long pause] ... [quiet, haunted, far away] Lots of foremen out there.",
    'cs_bc_vesk_2': "[snapping out of it, gruff] Rail's open. Crane Yard. [cocky grin] Let's go unplug something.",
    'cs_ci_vesk_1': "[low, tense whisper] Nobody leaves a spot that empty. [uneasy] Something's parking there.",
    'cs_ci_vesk_2': "[cracks knuckles] [cocky, squaring up] I'm retired, you know.",
    'respawn_1': "[groans in pain] Ugh. [wheezing] I'm getting too old for this.",
    'bp_vesk_clockout': "[catching his breath, smug] And... clocked out.",
    # ---- outro
    'outro_03': "[genuinely offended, voice cracking] Only NINE?!",
    'cs_out_vesk_1': "[snorts, mocking] He talks a lot for a guy with a chimney on his head.",
    'outro_09': "[long, weary sigh] A giant robot foreman. [deadpan] Of course.",
    'outro_11': "[hopeful, almost begging] Back to my chair?",
    'fund_statue_1': "[flat, disbelieving] A statue. Of me. [grumbling] That I paid for.",
    # ---- set pieces
    'sp_drum_2': "[running, out of breath, furious] I. Hate. Running!",
    'sp_lift_2': "[angry, protective] Nobody tows my ride!",
    'sp_gate_rumble': "[low, uneasy] Feel that? [whispering] Something big is pacing in there.",
    # ---- banter on the routes
    'banter_old_maggie_2': "[gruff, a little fond] Anyone who's sweet-talked her gearbox at four in the morning.",
    'banter_bertha_2': "[flat] She dropped a container on my truck. [pause] We don't talk.",
    'banter_grumpy_gull_2': "[annoyed, quick, stressing each word] I am NOT. A. Gull.",
    'banter_fish_market_2': "[grimacing] Everything smells worse before coffee.",
    'banter_khrb_2': "[grumbling] I fixed their transmitter once. [pause, disgusted] They paid me in polka records.",
    'banter_antenna_farm_2': "[sighs] And every one of them needs a man on a ladder in the rain.",
    'banter_cableway_2': "[scoffs] I rebuilt that bullwheel. [grumbling] I'm not paying to sit under it.",
    'banter_barge_2': "[dry] Same as you. [pause, smirking] Hot air, and nobody asking questions.",
    'banter_secret_flue_1': "[skeptical] You want me to kick a wall. [flat] Repeatedly.",
    'banter_secret_sign_1': "[groaning] Slide under it. [muttering] My knees just filed a complaint.",
    'banter_secret_twin_1': "[suspicious] Who strings two cables side by side and then cuts one?",
    'banter_secret_pop_1': "[wary] A rail that ends in thin air. [cocky] That's not a rail, that's a dare.",
    'banter_secret_pop_3': "[grumbling] I do now. [sighs, giving in] Fine.",
    # ---- arriving in areas
    'l61_arrive_plaza_1_2': "[dry] Mostly. Don't set anything by it.",
    'l61_arrive_terrace_1_1': "[grumbling] Market Terrace. Every staircase has a vendor on it.",
    'l61_arrive_gardens_1_2': "[gruff but soft] Don't step on anything that's trying to grow.",
    'l61_arrive_docks_1_2': "[wry, proud] That's not rust. That's honest work.",
    'l61_arrive_mast_1_1': "[winded, sighing] Signal Mast. Always a lot of stairs with this one.",
    'l61_arrive_yard_1_2': "[low, wary] Quiet never lasts. Stay close.",
    # ---- idle chatter with Dodger
    'l61_idle_1_2': "[amused grumble] Don't tempt them.",
    'l61_idle_2_1': "[muttering, content] Peace and quiet. I could get used to this.",
    'l61_idle_3_2': "[thinking, then flat] My knees.",
    'l61_idle_4_2': "[flat, instant] It's a lamppost.",
    'l61_idle_5_1': "[gruff] Keep your sensors open. Grudd's bots don't knock.",
    'l61_idle_6_2': "[dry] Give it time.",
    'l61_idle_7_2': "[dry, eyebrow up] Eleven percent. Generous.",
    'l61_idle_plaza_1_2': "[grumbling] They also have opinions about my head.",
    'l61_idle_plaza_2_2': "[stomach rumble] [trying to stay serious] Focus.",
    'l61_idle_docks_1_2': "[shrugs, dry] Somewhere with a worse job than ours.",
    'l61_idle_docks_2_1': "[approving, slow] Good crane work. Slow, steady, no showing off.",
    'l61_idle_gardens_1_2': "[soft, grudging] Nice, isn't it.",
    'l61_idle_gardens_2_2': "[frozen, whispering] Don't. Move. [pause, nervous whisper] Is it gone?",
    'l61_idle_terrace_1_1': "[wary] Everyone here sells something. [pause] Nobody sells quiet.",
    'l61_idle_terrace_2_2': "[flat, instant] No.",
    'l61_idle_mast_1_2': "[uneasy, dry] I'd rather see less. And be lower.",
    'l61_idle_yard_1_2': "[gruff] Big things fall hard. Don't stand under them.",
    'l61_idle_junkyard_1_2': "[defensive] It has character. [pause, proud] And a chair.",
    # ---- streaks, hurt, relief, pickups, shop, moves
    'l61_streak_5_1': "[satisfied grunt] Next.",
    'l61_streak_6_1': "[cocky, cheerful] Anyone else need adjusting?",
    'l61_streak_7_1': "[smug] That's what I call a tune-up.",
    'l61_worry_vesk_1_1': "[strained, grunting] I've had worse. [grunts] Not much worse.",
    'l61_worry_vesk_2_1': "[pained, quick] Ow. Ow, ow, ow.",
    'l61_relief_2_1': "[exhales] Better. [quick, embarrassed] Don't tell anyone I said ow.",
    'l61_collect_washer_2_1': "[pleased, nostalgic] Scrap hunting. Just like the old days.",
    'l61_collect_washer_4_1': "[satisfied grunt] Every bit counts.",
    'l61_collect_page_1_2': "[suspicious] Hang on to it.",
    'l61_vendor_1_2': "[grumbling] Don't spend it all in one place.",
    'l61_vendor_2_1': "[suspicious, side-eye] Never trust a shop that smiles that much.",
    'l61_move_dash_1_2': "[pleased grunt, cocky] Still got it.",
    'l61_move_glide_1_2': "[flat] It does not help.",
    'l61_move_slam_1_2': "[grinning grunt] The floor had it coming.",
    # ---- fights
    'l61_fight_start_4_1': "[cracking knuckles, cocky] Right. Let's go to work.",
    'l61_fight_start_5_1': "[low growl] Grudd's sent more tin.",
    'l61_fight_start_6_1': "[sighs, hefting the wrench] Fine. [cocky] I was getting bored anyway.",
    'l61_fight_end_1_1': "[satisfied exhale] Done. [pause] Anybody else? [smug] Didn't think so.",
    'l61_fight_end_2_1': "[wiping hands, pleased] Another tidy job.",
    'l61_fight_end_3_2': "[dry] Tell the scrap collectors it's their lucky day.",
    'l61_fight_end_4_2': "[gruff, fond] Keep counting.",
    'vesk_hurt_1': "[grunts in pain] Ugh!",
    'vesk_hurt_2': "[yelps, angry] Hey!",
    'vesk_hurt_3': "[offended grunt] Rude!",
    'vesk_hurt_4': "[pained groan] Oof. My back.",
    'vesk_hurt_5': "[angry snarl] Watch it, tin can!",
    'vesk_hurt_6': "[sharp hiss of pain] Agh, that stings!",
    'vesk_kill_1': "[satisfied grunt] Scrap.",
    'vesk_kill_2': "[smug] Back to the pile.",
    'vesk_kill_3': "[mocking] Should've stayed in the box.",
    'vesk_kill_4': "[bored, impatient] Next.",
    'vesk_kill_5': "[dark chuckle] Recycled.",
    'vesk_kill_6': "[cackles] Ha! Still got it.",
    'vesk_kill_7': "[shouting, fired up] Who's next?!",
    'vesk_overheat_1': "[panicked, shaking his hand] Hot, hot, hot!",
    'vesk_overheat_2': "[frustrated, blowing on it] Gotta let it cool.",
    'vesk_buy_1': "[reluctant sigh] Fine. I'll take it.",
    'vesk_buy_2': "[suspicious, grumbling] This better work.",
    'vesk_empty_1': "[annoyed] Out. [sarcastic] Of course it is.",
    'vesk_empty_2': "[frustrated] Empty! [shouting] Somebody find me a crate!",
    'vesk_empty_3': "[dry, sarcastic] Click. That's the sound of bad planning.",
    'vesk_levelup_1': "[surprised, impressed] Huh. That actually feels better.",
    'vesk_levelup_2': "[excited, grinning] Now we are talking! [chuckles] Mostly to myself.",
    'vesk_levelup_3': "[pleased laugh] Tuned it up. Like riding a bike. [mischievous] A bike that shoots.",
    'vesk_crack_1': "[smug] Shell's off. [mocking] Now you're just a ball.",
    'vesk_crack_2': "[satisfied grunt] Cracked like a walnut.",
    'vesk_crack_3': "[dry, sarcastic] Nice armour. Was.",
    'vesk_quakeJump_1': "[effort] Hup! [taunting] Missed me!",
    'vesk_quakeJump_2': "[breathless, cocky] Too slow, big guy.",
    'vesk_quakeJump_3': "[grunts, landing hard] Oof. [annoyed] My knees are retired too.",
    'vesk_clear_1': "[exhales, dusting off his hands] Done. [grumbling] Where's my coffee?",
    'vesk_clear_2': "[gruff, satisfied] That's that.",
    'vesk_clear_3': "[sarcastic] Another fun day off.",
    'vesk_clear_4': "[tired chuckle] Still got it. [grumbling] Unfortunately.",
    'vesk_skirmish_1': "[annoyed groan] Can't even cross a bridge in peace.",
    'vesk_skirmish_2': "[exasperated] More of them? [growling] Fine.",
    'vesk_skirmish_3': "[wary] Company. [cracks knuckles, cocky] Alright.",
    'vesk_jobStamps_1': "[interested] Press stamps. [thinking, scheming] Bet they'd go off with a proper slam from up high. [quick] Five of 'em, before the horn.",
}

def strip(t): return re.sub(r'\[[^\]]*\]\s*', '', t).replace('...', '').strip()
def words(t): return re.sub(r"[^a-z' ]", ' ', t.lower().replace('-', ' ')).split()

def voice_id():
    return VOICE or open(VOICE_FILE).read().strip()

def tts(text, path, stability):
    body = json.dumps({'text': text, 'model_id': 'eleven_v3',
                       'voice_settings': {'stability': stability, 'similarity_boost': 0.8, 'use_speaker_boost': True}}).encode()
    r = urllib.request.Request(f'https://api.elevenlabs.io/v1/text-to-speech/{voice_id()}?output_format=mp3_44100_128',
                               data=body, headers={'Content-Type': 'application/json', 'xi-api-key': KEY})
    open(path, 'wb').write(urllib.request.urlopen(r, timeout=180).read())

def stt(path):
    bnd = 'pilot7b3f'
    data = open(path, 'rb').read()
    body = (f'--{bnd}\r\nContent-Disposition: form-data; name="model_id"\r\n\r\nscribe_v1\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="language_code"\r\n\r\neng\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="tag_audio_events"\r\n\r\nfalse\r\n'
            f'--{bnd}\r\nContent-Disposition: form-data; name="file"; filename="a.mp3"\r\nContent-Type: audio/mpeg\r\n\r\n').encode() + data + f'\r\n--{bnd}--\r\n'.encode()
    r = urllib.request.Request('https://api.elevenlabs.io/v1/speech-to-text', data=body,
                               headers={'Content-Type': f'multipart/form-data; boundary={bnd}', 'xi-api-key': KEY})
    return json.loads(urllib.request.urlopen(r, timeout=180).read()).get('text', '')

def expressiveness(path):
    import numpy as np, librosa
    y, sr = librosa.load(path, sr=22050)
    f0, vf, _ = librosa.pyin(y, fmin=60, fmax=600, sr=sr, frame_length=1024)
    f = f0[vf & ~np.isnan(f0)]
    rms = librosa.feature.rms(y=y)[0]; db = 20 * np.log10(rms[rms > rms.max() * 0.05] + 1e-9)
    lr = float(np.percentile(db, 95) - np.percentile(db, 10)) if len(db) else 0.0
    if len(f) < 5: return lr / 4, len(y) / sr, 0.0
    st = 12 * np.log2(f / np.median(f))
    return float(np.std(st)) + lr / 4, len(y) / sr, float(np.median(f))

def take(lid, k):
    os.makedirs(TMP, exist_ok=True)
    mp3 = f'{TMP}/{lid}__{k}.mp3'
    meta = mp3 + '.json'
    if os.path.exists(meta): return json.load(open(meta))
    stab = 0.5 if k == TAKES - 1 and TAKES > 2 else 0.0
    if not os.path.exists(mp3): tts(LINES[lid], mp3, stab)
    heard = stt(mp3)
    match = difflib.SequenceMatcher(None, words(strip(LINES[lid])), words(heard)).ratio()
    score, dur, med = expressiveness(mp3)
    m = {'mp3': mp3, 'stability': stab, 'heard': heard, 'match': round(match, 3), 'score': round(score, 3), 'dur': round(dur, 2), 'f0': round(med, 1)}
    json.dump(m, open(meta, 'w')); return m

def pick(lid, ms, f0_mid):
    import math
    exp = 0.9 + len(strip(LINES[lid])) * 0.07
    loud = re.search(r'shout|yell|panic|!', LINES[lid]) is not None
    # same character: a calm take more than ~7 semitones off the voice's usual pitch has drifted off-voice
    def on_voice(m): return loud or not m.get('f0') or abs(12 * math.log2(m['f0'] / f0_mid)) < 7
    ok = [m for m in ms if m['match'] >= 0.8 and m['dur'] < exp * 2.6 + 1.5 and on_voice(m)]
    if not ok: ok = sorted(ms, key=lambda m: -m['match'])[:1]
    best_match = max(m['match'] for m in ok)
    ok = [m for m in ok if m['match'] >= best_match - 0.05]   # a misheard word beats a bigger performance
    return max(ok, key=lambda m: m['score'])

def to_ogg(mp3, lid):
    os.makedirs(OUT, exist_ok=True)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', mp3, '-af',
                    'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,'
                    + HELMET + ',loudnorm=I=-17:TP=-1.5:LRA=11',
                    '-ar', '44100', '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', f'{OUT}/{lid}.ogg'], check=True)

if __name__ == '__main__':
    import statistics
    ids = sys.argv[1:] or list(LINES)
    res = {}
    with cf.ThreadPoolExecutor(4) as ex:
        futs = {ex.submit(take, lid, k): (lid, k) for lid in ids for k in range(TAKES)}
        for f in cf.as_completed(futs):
            lid, k = futs[f]
            try: res.setdefault(lid, []).append(f.result())
            except Exception as e: print('ERR', lid, k, e, flush=True)
    f0s = [m['f0'] for v in res.values() for m in v if m.get('f0')]
    f0_mid = statistics.median(f0s) if f0s else 150.0
    print('voice median f0', f0_mid)
    report = {}
    for lid in ids:
        if lid not in res: continue
        best = pick(lid, res[lid], f0_mid); to_ogg(best['mp3'], lid)
        report[lid] = {'chosen': os.path.basename(best['mp3']), 'takes': res[lid]}
        print(f"{lid:24s} take {best['mp3'][-5]} match {best['match']:.2f} score {best['score']:.2f} f0 {best['f0']} | {best['heard']}", flush=True)
    json.dump(report, open(f'{TMP}/report.json', 'w'), indent=1)
