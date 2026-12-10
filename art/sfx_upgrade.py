"""Sounds for the weapon level-up moment and Chrome Nibs (2026-12-09; systems/levelup_show.gd, systems/tuneup.gd).
Same pipeline as art/sfx_snd83.py (ElevenLabs sound-generation -> trimmed, levelled mono ogg in godot/audio/sfx).
   python3 art/sfx_upgrade.py [names...]      (ElevenLabs; cached)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/el_upgrade'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
base.FX = {
 'lvup_gather': ("Cartoon sci-fi power-up gather: a fast rising whoosh with tiny metal scrap pieces tinkling and swirling inward, building tension, ends abruptly, no music", 0.9, -20.0, {}),
 'lvup_build': ("Cartoon sci-fi weapon upgrade: a quick mechanical clank-clunk of parts snapping together, a short hydraulic hiss, then a bright sparkling two-note chime sting, punchy and satisfying", 1.4, -18.0, {}),
 'lvup_v5': ("Big cartoon sci-fi weapon evolution: a deep power-up hum swelling up, a heavy metal lock-in clunk, then a triumphant sparkling synth brass sting with a shimmering tail, exciting, short", 2.4, -17.0, {}),
 'nib_pickup': ("A small precious chrome gem picked up: a bright crystalline glassy chime sparkle with a tiny metallic ting, magical, short", 0.8, -21.0, {}),
}
if __name__ == '__main__':
    import concurrent.futures as cf, json
    names = sys.argv[1:] or list(base.FX)
    log = json.load(open(base.COST)) if os.path.exists(base.COST) else {}
    with cf.ThreadPoolExecutor(3) as ex:
        for f in cf.as_completed([ex.submit(base.gen_fx, n) for n in names]):
            try:
                n, info, c = f.result(); print(n, info, f'cost={c}', flush=True)
                if c: log[n] = log.get(n, 0) + c
            except Exception as e: print('ERR', e, flush=True)
    json.dump(log, open(base.COST, 'w'), indent=1)
    print('credits spent on this pass so far:', sum(log.values()))
