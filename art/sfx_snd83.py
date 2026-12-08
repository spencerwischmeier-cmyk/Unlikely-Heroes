"""Sounds for the snd83 pass (react73 awnings, life70 bots/forklift/welders/sky traffic, life77 confetti, event78 props,
look68 beacons). Same pipeline as art/sfx_snd50.py (ElevenLabs sound-generation -> trimmed, levelled mono ogg in
godot/audio/sfx). All files are s83_*; `--no-snd83` drops them (scripts/level/snd83/snd83.gd falls back to older sounds).
   python3 art/sfx_snd83.py [names...]      (ElevenLabs; cached)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/claude-0/el/snd83'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
base.FX = {
 's83_awning_boing_1': ("Cartoon bouncy boing of a stretched canvas awning springing back, soft fabric thump with a short springy twang, no voices", 0.7, -21.0, {}),
 's83_awning_boing_2': ("Soft trampoline-like canvas bounce, a rubbery springy boing with a cloth flap, short, cartoon", 0.7, -21.0, {}),
 's83_bot_servo_1': ("Small worker robot walking: short whirring servo motors and a light metal clack, tiny, mechanical", 0.5, -23.0, {}),
 's83_bot_servo_2': ("Little robot arm servo whirr and a soft clunk as it shifts a crate, short", 0.5, -23.0, {}),
 's83_forklift_putt': ("Small electric forklift driving slowly: a low motor whine and hum with a soft rattle of the forks, short loopable burst", 1.4, -23.0, {}),
 's83_weld_sizzle': ("Arc welder: crackling sizzling electric spatter and a hissing buzz as metal is welded, short burst", 0.8, -22.0, {}),
 's83_skycar_pass': ("Small hovering flying car passing by: a smooth electric whoosh with a soft rising and falling engine whine, doppler", 2.5, -24.0, {}),
 's83_blimp_drone': ("Big slow airship passing overhead: low propeller drone and soft engine thrum swelling and fading, distant", 4.0, -25.0, {}),
 's83_confetti_pop': ("Party popper: a bright pop followed by light paper confetti fluttering and a happy little crowd cheer", 1.2, -20.0, {}),
 's83_fruit_net': ("Fruit tumbling into a rope net: soft thumps and wobbly rolls, then rope creaking, cartoon", 1.2, -21.0, {}),
 's83_valve_burst': ("Rusty pipe valve wheel squeak then a burst of water gushing out of a fountain, splashy whoosh", 1.4, -20.0, {}),
 's83_tug_horn': ("Small tugboat horn: two short friendly toots, hoarse brass blast, harbour", 1.6, -19.0, {}),
 's83_gen_start': ("Old petrol generator cranking and sputtering then catching into a steady rumbling chug, short", 2.0, -21.0, {}),
 's83_lamp_on': ("Street lamp switching on: a heavy relay clunk and a faint electric buzz warming up with a soft ping", 0.8, -22.0, {}),
 's83_kite_flap': ("A kite fluttering and snapping in the wind: light cloth flaps and a string whistle, short", 1.2, -24.0, {}),
 's83_pinwheel': ("Toy plastic pinwheel spinning fast in the breeze, light ratcheting whirr", 1.2, -26.0, {}),
 's83_beacon_blip': ("Single soft electronic beacon blip, a mellow round sonar-like ping, clean", 0.35, -26.0, {}),
}
if __name__ == '__main__':
    import concurrent.futures as cf, json
    names = sys.argv[1:] or list(base.FX)
    log = json.load(open(base.COST)) if os.path.exists(base.COST) else {}
    with cf.ThreadPoolExecutor(4) as ex:
        for f in cf.as_completed([ex.submit(base.gen_fx, n) for n in names]):
            try:
                n, info, c = f.result(); print(n, info, f'cost={c}', flush=True)
                if c: log[n] = log.get(n, 0) + c
            except Exception as e: print('ERR', e, flush=True)
    json.dump(log, open(base.COST, 'w'), indent=1)
    print('credits spent on this pass so far:', sum(log.values()))
