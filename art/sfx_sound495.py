"""Sounds for the sound495 pass (area soundscapes: variety for the most repeated one-shots, a voice for things on screen that
were silent). Same pipeline as art/sfx_snd114.py (ElevenLabs sound-generation -> trimmed, levelled mono ogg in godot/audio/sfx).
<name>_1.. next to an existing <name>.ogg are variants of it (Snd.pick takes one at random). `--no-sound495` drops every file
listed in scripts/level/sound495/sound495.gd FILES.
   python3 art/sfx_sound495.py [names...]      (ElevenLabs; cached)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/el_sound495'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
# name: (prompt, seconds, target LUFS, options). 'as': the file name it is saved under; 'af': an ffmpeg filter put on it
# before levelling (the generator leaves a lot of sub-bass, which small speakers drop and the loudness meter counts).
FX = {
 # variants of single-file one-shots (levels match the file they join)
 'gull_call': ("Three separate short seagull cries over a harbour, each one different, about one second of silence between them, dry, no waves", 5.0, -16.0, {'split': 3}),
 'clank_a': ("Three separate single metal clanks in a scrapyard, each one different: a dropped wrench, a chain link, a dull pipe knock, one second of silence between them", 5.0, -20.0, {'as': 'os_clank_1', 'af': 'atrim=0:1.22,afade=t=out:st=1.1:d=0.1'}),
 'clank_b': ("A steel wrench dropped once on a metal floor, one ringing clank with a short bounce, dry", 1.4, -20.0, {'as': 'os_clank_2', 'af': 'highpass=f=90'}),
 'os_bird1': ("Three separate short songbird phrases, each a different melody, one second of silence between them, clean close recording", 5.0, -20.0, {'split': 3}),
 'servo_a': ("One short high pitched toy robot arm motor whir, quick bzzt up, clean, dry", 0.6, -22.7, {'as': 's83_bot_servo_3', 'af': 'highpass=f=250'}),
 'servo_b': ("One short small electric gear motor turning, light plastic whirr going down, clean, dry", 0.7, -22.7, {'as': 's83_bot_servo_4', 'af': 'highpass=f=250'}),
 # things on screen that had no sound
 's495_steam': ("Gentle steam leaking steadily from a pipe vent, soft airy hiss with slight breathing, constant, loop", 5.0, -24.0, {'loop': True, 'af': 'lowpass=f=6500'}),
 's495_drum_fire': ("Small fire burning in a metal oil drum, soft low flames and light crackles, constant, loop", 6.0, -24.0, {'loop': True}),
 's495_press': ("Old jammed hydraulic scrap press straining: a low metal groan, then a short hiss of pressure release", 2.5, -21.0, {}),
 's495_drip': ("Four separate single water drips falling into a shallow puddle, each different, silence between them, soft and clear", 4.0, -25.0, {'split': 3}),
 's495_spray': ("Water leaking from a cracked pipe, thin steady spray splashing lightly on a wooden dock, constant, loop", 5.0, -24.0, {'loop': True}),
 'foundry_b': ("Factory furnace roaring steadily behind a wall, airy burner roar with clattering metal rollers and a turning gear, constant, loop", 10.0, -22.0, {'loop': True, 'as': 's495_foundry', 'af': 'highpass=f=70,lowpass=f=7000'}),
 's495_yard_work': ("Three separate distant heavy factory sounds echoing across a big yard: a steel beam set down, a slow ratcheting chain hoist, a big hammer strike, silence between them", 8.0, -22.0, {'split': 2, 'af': 'highpass=f=90'}),
 'yard_work_c': ("Chain hoist ratcheting slowly in a big metal hall, clicking links, medium distance with echo", 2.5, -22.0, {'as': 's495_yard_work_3', 'af': 'highpass=f=90'}),
 'city_bell': ("Old church clock tower bell ringing three slow strokes across a town, clear with long echo, no wind", 5.0, -23.0, {'as': 's495_city_1', 'af': 'highpass=f=150,lowpass=f=3500'}),
 'city_tram': ("Old street tram ringing its bell twice and rolling past on rails a few streets away, clear", 4.0, -23.0, {'as': 's495_city_2', 'af': 'highpass=f=150,lowpass=f=3500'}),
 'city_work': ("Carpenter hammering nails on a rooftop a few streets away, five knocks with street echo, clear", 3.0, -23.0, {'as': 's495_city_3', 'af': 'highpass=f=150,lowpass=f=3500'}),
 'glass_b': ("Leaves and vines rustling softly in a light breeze with one lazy bumblebee drifting about, close, calm, constant, loop", 10.0, -25.0, {'loop': True, 'as': 's495_glasshouse', 'af': 'highpass=f=90,lowpass=f=7500'}),
 's495_tea': ("Three separate soft teahouse sounds: a china cup set on a saucer, a spoon stirring a cup, tea pouring, silence between them", 6.0, -24.0, {'split': 2}),
}
base.FX = FX

def gen(name):
    """generate (cached) into a scratch folder, filter, level, and save under the final name(s)"""
    text, secs, lufs, opt = FX[name]
    out = base.SFX
    r = base.gen_fx(name)                                # writes <name>.ogg / <name>_1.ogg ... and the wavs in TMP
    parts = [f'{name}_{i + 1}' for i in range(opt.get('split', 0))] or [name]
    for p in parts:
        final = opt.get('as', p)
        if not os.path.exists(f'{base.TMP}/{p}.wav'): continue
        if 'af' in opt:
            base.ff(f'{base.TMP}/{p}.wav', f'{base.TMP}/{p}_f.wav', opt['af'])
            base.level(f'{base.TMP}/{p}_f.wav', f'{out}/{final}.ogg', lufs)
        elif final != p: os.replace(f'{out}/{p}.ogg', f'{out}/{final}.ogg')
        if final != p and os.path.exists(f'{out}/{p}.ogg'): os.remove(f'{out}/{p}.ogg')
    return r

if __name__ == '__main__':
    import concurrent.futures as cf, json
    names = sys.argv[1:] or list(FX)
    log = json.load(open(base.COST)) if os.path.exists(base.COST) else {}
    with cf.ThreadPoolExecutor(3) as ex:
        for f in cf.as_completed([ex.submit(gen, n) for n in names]):
            try:
                n, info, c = f.result(); print(n, info, f'cost={c}', flush=True)
                if c: log[n] = log.get(n, 0) + c
            except Exception as e: print('ERR', e, flush=True)
    json.dump(log, open(base.COST, 'w'), indent=1)
    print('credits spent on this pass so far:', sum(log.values()))
