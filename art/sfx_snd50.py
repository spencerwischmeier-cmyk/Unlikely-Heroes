"""Sounds for the living-world ambience pass (snd50): positional ambience (water lapping, hull creaks, wind on cables,
distant air traffic) and one distinct sound per reactive prop kind (tin cans, buckets, crates, lanterns, foliage, puddles).
Same pipeline as art/sfx_audio35.py (ElevenLabs sound-generation -> trimmed, levelled mono ogg in godot/audio/sfx).
All files are s50_*; `--no-snd50` drops them (scripts/systems/ambient_emitters.gd falls back to older sounds).
   python3 art/sfx_snd50.py [names...]      (ElevenLabs; cached)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/claude-0/el/snd50'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
base.FX = {
 's50_water_lap': ("Gentle water lapping against a wooden pier and a metal hull, soft slow slaps and gurgles, calm harbour, no voices, loop", 5.0, -26.0, {'loop': True}),
 's50_hull_creak_1': ("A big wooden boat hull and dock timbers groaning slowly as they shift on the water, one low creak", 2.0, -24.0, {}),
 's50_hull_creak_2': ("Old ship planks and a mooring post creaking and knocking softly in the swell, short", 1.6, -24.0, {}),
 's50_cable_wind': ("Wind whistling and humming through taut steel cables and wires high above a city, airy eerie hum, no voices, loop", 5.0, -27.0, {'loop': True}),
 's50_air_traffic': ("Airplane flyby: a distant propeller airship engine droning past high overhead, rumbling hum swelling then fading away", 6.0, -26.0, {}),
 's50_splash_1': ("A small boot stepping in a shallow puddle: a light wet splash and a few drips, cartoon, short", 0.7, -21.0, {}),
 's50_splash_2': ("Quick shallow puddle splash, a wet slap and sprinkle of droplets, short", 0.7, -21.0, {}),
 's50_can_tumble_1': ("An empty tin can knocked over rolling and rattling on concrete, a tinny clatter that settles, short", 1.4, -22.0, {}),
 's50_can_tumble_2': ("A light empty aluminium can tumbling and clinking along a hard floor, tinny rolling, short", 1.3, -22.0, {}),
 's50_bucket_clang': ("A metal bucket knocked over, a hollow tin clang and a rolling rattle as it wobbles to rest, short", 1.4, -21.0, {}),
 's50_crate_thud_1': ("A wooden crate tipped over and tumbling, a dull wooden thud with a plank rattle, short", 0.9, -21.0, {}),
 's50_crate_thud_2': ("An empty wooden box falling on a stone floor, a hollow knock and clatter, short", 0.8, -21.0, {}),
 's50_foliage_rustle_1': ("Brushing through a leafy garden hedge, a soft quick leaf rustle and twig swish, short", 0.8, -23.0, {}),
 's50_foliage_rustle_2': ("Tall grass and bushes swishing as someone walks through, a soft leafy brush, short", 0.8, -23.0, {}),
 's50_lantern_creak_1': ("A small hanging metal lantern swinging on a chain, a soft squeaky hinge creak and a tiny clink", 1.1, -24.0, {}),
 's50_lantern_creak_2': ("A paper lantern cage and chain swaying, a faint rusty squeak and a light tinkle", 1.0, -24.0, {}),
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
