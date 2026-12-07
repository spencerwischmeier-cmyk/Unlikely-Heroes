"""Sounds for the snd114 pass (sounds of life for the existing porter bot, pigeons, townsfolk, dock crews and chat pairs).
Same pipeline as art/sfx_snd83.py (ElevenLabs sound-generation -> trimmed, levelled mono ogg in godot/audio/sfx).
All files are s114_*; `--no-snd114` drops the whole layer (scripts/level/snd114/snd114.gd).
   python3 art/sfx_snd114.py [names...]      (ElevenLabs; cached)"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/claude-0/-home-user/5e25142b-515e-5151-aee2-8e6496764f06/scratchpad/el114'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
base.FX = {
 's114_pigeon_coo': ("A pigeon cooing softly, two low gentle 'hroo-hroo' coos, close and calm, no other sounds", 1.2, -24.0, {}),
 's114_wing_flap': ("A few pigeons suddenly flapping their wings and taking off, quick feathery wing claps, short", 0.8, -23.0, {}),
 's114_murmur': ("Two or three people chatting quietly at a distance, indistinct low murmur of friendly conversation, a soft laugh, no clear words", 2.0, -26.0, {}),
 's114_cheer_far': ("A small group of townsfolk cheering and clapping happily from a distance, short, muffled, no words", 1.8, -24.0, {}),
 's114_crew_clank': ("Dock workers working: a spanner tapping a metal pipe and a light clank of a crate being set down, short, distant", 1.0, -24.0, {}),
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
