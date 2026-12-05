"""Sounds for the 2026-12-05 coverage pass (audio35): features that went in with a placeholder sound or none
(foes21, combat24, weapons25, teach27, geo23/geo26/edges28, rails31, story30, boss33). Same pipeline as
art/sfx_audio20.py (ElevenLabs sound-generation -> trimmed, loudness-levelled mono ogg in godot/audio/sfx, vorbis q5),
cached in its own TMP. Every file is named a35_*; `--no-audio35` drops them all (snd.gd) and the callers go back to
what they played before (scripts/audio35.gd). Levels sit with the family each one plays next to
(art/loudness_audit.py; these are mono, so about 3 dB under a stereo neighbour of the same loudness).
   python3 art/sfx_audio35.py [names...]      (ElevenLabs; cached)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/claude-0/el/audio35'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
base.FX = {
 # ---- foes21 (rivet glint, roller pack turns, off-screen fuse)
 'a35_glint_1': ("A quick bright metallic glint: a tiny high sparkle ting, light flashing off a steel rivet, cartoon", 0.5, -21.0, {}),
 'a35_glint_2': ("Tiny shiny shing, a single bright sparkle twinkle off polished metal, cartoon", 0.5, -21.0, {}),
 'a35_roller_rev_1': ("A small cartoon robot ball revving its little motor eagerly before charging, short zippy rising whirr", 0.6, -18.0, {}),
 'a35_roller_rev_2': ("Tiny wind-up toy motor revving up fast, a quick buzzy rev and a squeak, cartoon", 0.6, -18.0, {}),
 'a35_fuse_warn': ("Short urgent game alert: a quick fizzing fuse hiss with two rapid high warning beeps", 0.5, -21.0, {}),
 # ---- combat24 (rattle stars, coil quench, quick draw, swing cancel)
 'a35_rattle_1': ("Cartoon dizzy stars: a quick twinkly tweeting birdie chirp with a little bell jingle, dazed", 0.8, -21.0, {}),
 'a35_rattle_2': ("Cartoon daze: tiny tinkling stars circling a head, a short glockenspiel twirl and a cuckoo tweet", 0.8, -21.0, {}),
 'a35_cash_1': ("Short bright bonus hit: a crunchy metal clank with a sparkly ding, arcade", 0.4, -20.0, {}),
 'a35_cash_2': ("Quick satisfying hit bonus: a punchy clink and a bright little chime, arcade", 0.4, -20.0, {}),
 'a35_quench': ("Hot metal coil cooled by a quick hit: a short sharp steam hiss with a little metallic tick", 0.6, -20.0, {}),
 'a35_quick_draw': ("Fast blaster drawn from a holster: a quick leather slap and a crisp cocking click, cartoon", 0.4, -19.0, {}),
 'a35_swing_cancel': ("A quick light swish cut short, a tiny cloth flick, cartoon", 0.35, -22.0, {}),
 # ---- weapons25 (Hive BONK, Scatter SWAT, light drone tink)
 'a35_bonk_1': ("Loud cartoon bonk sound effect: a hollow wooden block knock followed by a short springy boing", 0.45, -18.0, {}),
 'a35_bonk_2': ("Cartoon head bonk, a hollow coconut knock with a tiny wobble boing", 0.45, -18.0, {}),
 'a35_swat_1': ("Quick cartoon swat: a fly swatter thwack with a petal flutter, a bullet knocked away with a tiny zap", 0.45, -18.0, {}),
 'a35_swat_2': ("Snappy cartoon swat, a whippy slap and a little ricochet zing", 0.45, -18.0, {}),
 'a35_drone_tink_1': ("A tiny toy drone bouncing off a thick steel plate: a light thin tink with a small buzzy wobble", 0.35, -23.0, {}),
 'a35_drone_tink_2': ("Clear metallic tink: a small hard pellet bouncing off a steel plate, bright and short, with a tiny buzz", 0.35, -23.0, {}),
 'a35_drone_tink_3': ("Small bug-like robot bumping a metal shield: a soft tink and a tiny ricochet buzz", 0.35, -23.0, {}),
 # ---- teach27 (hint card)
 'a35_hint_card': ("Soft friendly game hint pop-up: a light paper card flip with a gentle two-note marimba chime", 0.6, -22.0, {}),
 # ---- geo23 / geo26 / edges28 (boom bars, lift gates, rope rails)
 'a35_bar_up': ("Striped parking barrier arm swinging up: a short motor whirr and a clunk with a springy rattle at the top, cartoon", 0.9, -21.0, {}),
 'a35_bar_down': ("Parking barrier arm lowering and landing on its rest with a light metal clack, short motor whirr", 0.9, -21.0, {}),
 'a35_rope_creak_1': ("Rope railing leaned against: a short taut rope creak and a wooden post knock", 0.6, -22.0, {}),
 'a35_rope_creak_2': ("Thick hemp rope stretched by a bump, a quick creak and a soft wooden thud", 0.6, -22.0, {}),
 # ---- rails31 (guard shimmer bump, rail-top wobble)
 'a35_guard_bump_1': ("Soft energy safety field bump: a short springy electric bwomm with a light shimmering fizz, cartoon", 0.5, -21.0, {}),
 'a35_guard_bump_2': ("Gentle force field push back: a muffled elastic boing with a sparkly electric shimmer", 0.5, -21.0, {}),
 'a35_rail_wobble_1': ("Cartoon wobble on a metal railing: a quick springy rail boing with a sneaker scuff", 0.6, -20.0, {}),
 'a35_rail_wobble_2': ("Teetering on a metal pipe rail: a shoe scrape and a wobbly metallic wub-wub, cartoon", 0.6, -20.0, {}),
 # ---- story30 (notices, crew chatter, the Haul, the OUTBOUND pile)
 'a35_notice': ("A paper notice flapping on a wooden board in the wind, a crisp rustle and a tack tap", 0.8, -22.0, {}),
 'a35_crew_beep_a': ("Grumpy little work robot talking in gruff low burbly beeps, three separate short phrases with pauses between them, cartoon", 3.0, -20.0, {'cut': [(0.0, 1.25), (1.25, 2.0), (2.0, 2.85)]}),
 'a35_crew_beep_b': ("Nervous little work robot talking in quick high warbly bloops, three separate short phrases with pauses between them, cartoon", 3.0, -20.0, {'cut': [(0.0, 0.95), (0.95, 1.95), (1.95, 2.9)]}),
 'a35_scramble': ("Two small cartoon robots startled and scurrying away: a squeaky wheel skitter and a panicked beep-boop", 1.2, -19.0, {}),
 'a35_haul_trundle': ("Distant line of small wheeled robots trundling along a metal road, rattling wheels and creaking heavy loads, steady, loop", 3.0, -21.0, {'loop': True}),
 'a35_haul_load': ("Heavy furniture load creaking and wobbling on a carrier robot, wood and metal groan, distant", 1.2, -21.0, {}),
 'a35_outbound': ("Cargo strapped on pallets: a ratchet strap tightening with clicks, a plastic wrap crinkle, then a dull stamp thunk", 1.2, -21.0, {}),
 # ---- boss33 (JUMP! sweep teach, jib jam, strain, gold rail pulse, GRIND!)
 'a35_jump_cue': ("Cartoon rising slide whistle zip upward, quick and playful, a jump cue", 0.5, -19.0, {}),
 'a35_jib_jam': ("Giant steel crane arm ramming into a metal deck and jamming stuck: a huge crunch and a grinding metal shriek", 1.4, -16.0, {}),
 'a35_crane_strain': ("Huge machine motor straining under load: deep groaning hydraulic whine and creaking steel, struggling, loop", 2.5, -21.0, {'loop': True}),
 'a35_rail_pulse': ("Soft golden magic hum pulse: a warm bright shimmering chime swell", 0.6, -23.0, {}),
 'a35_grind_cue': ("Short bright arcade go cue: a rising metallic shing and a sparkly grind spark sizzle", 0.7, -19.0, {}),
}

def gen(name):
    """base.gen_fx, plus 'cut': takes cut at fixed times (the chatter came back as one unbroken babble, which the
    silence splitter can't part), each faded and levelled like the rest"""
    cut = base.FX[name][3].get('cut')
    if not cut: return base.gen_fx(name)
    text, secs, lufs, _ = base.FX[name]
    mp3 = f'{base.TMP}/{name}.mp3'; cost = 0
    if not os.path.exists(mp3):
        data, cost = base.post('https://api.elevenlabs.io/v1/sound-generation', {'text': text, 'duration_seconds': secs, 'prompt_influence': 0.6})
        open(mp3, 'wb').write(data)
    out = []
    for i, (a, b) in enumerate(cut):
        p = f'{base.TMP}/{name}_{i + 1}.wav'
        base.ff(mp3, p, f'atrim={a}:{b},asetpts=PTS-STARTPTS,afade=t=in:d=0.02,afade=t=out:st={b - a - 0.08:.3f}:d=0.08')
        out.append(base.level(p, f'{base.SFX}/{name}_{i + 1}.ogg', lufs))
    return name, ' | '.join(out), cost

if __name__ == '__main__':
    import concurrent.futures as cf, json
    names = sys.argv[1:] or list(base.FX)
    log = json.load(open(base.COST)) if os.path.exists(base.COST) else {}
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(gen, n) for n in names]):
            try:
                n, info, c = f.result(); print(n, info, f'cost={c}', flush=True)
                if c: log[n] = log.get(n, 0) + c
            except Exception as e: print('ERR', e, flush=True)
    json.dump(log, open(base.COST, 'w'), indent=1)
    print('credits spent on this pass so far:', sum(log.values()))
