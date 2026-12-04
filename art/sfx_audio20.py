"""Sounds for the 2026-12-04 in-game sound pass (audio20). Same pipeline as art/sfx_new_features.py (ElevenLabs
sound-generation -> trimmed, loudness-levelled mono ogg in godot/audio/sfx, vorbis q5), cached in its own TMP.
 - variants for the most repeated single-file sounds (art/mix_audit.py on story-auto and enemy-test logs):
   bolt impacts on stone / metal / wood, the armour tink (Plated Roller plates, the Scrap Hoarder's scrap wall),
   the Crane Bot's armour clang. Each is levelled to the file it joins (art/loudness_audit.py), so Snd's random
   pick changes the colour of the hit, not its level.
 - new: Fix-It Fund fireworks (launch whistle, burst crackle) and the wrench slam's ground impact.
The blaster's variants are not generated: blaster_1..3 are made from blaster.ogg itself (make_blaster_variants),
so the gun keeps its voice. All of these are listed in snd.gd AUDIO20_FILES; `--no-audio20` drops them.
   python3 art/sfx_audio20.py [names...]      (ElevenLabs; cached)
   python3 art/sfx_audio20.py --blaster       (the blaster variants, local only)"""
import os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/claude-0/el/audio20'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
base.FX = {
 # ---- variants (levels: the family's existing file, mono)
 'impact_stone_1': ("Small energy bolt hitting a stone wall: a short sharp crack with a little gravel spray", 0.5, -27.0, {}),
 'impact_stone_2': ("Tiny projectile smacking into concrete, quick chip and dusty patter", 0.5, -27.0, {}),
 'impact_metal_1': ("Small energy bolt hitting a steel plate: short bright ping with a tinny ring", 0.5, -22.0, {}),
 'impact_metal_2': ("Quick metallic tick of a pellet hitting a sheet metal panel, short dull clank", 0.5, -22.0, {}),
 'impact_wood_1': ("Small projectile thunking into a wooden plank, short dry knock with a splinter crack", 0.5, -28.0, {}),
 'impact_wood_2': ("Quick hollow tock of a pellet hitting a wooden crate", 0.5, -28.0, {}),
 'armor_tink_1': ("Energy bolt glancing off thick armour plating: a short high metallic tink and a ricochet zing", 0.4, -22.0, {}),
 'armor_tink_2': ("Small bullet deflecting off a steel shield, bright clink with a tiny ricochet whine", 0.4, -22.0, {}),
 'armor_tink_3': ("Pellet bouncing off a heavy iron plate, dull clank with a short ring", 0.4, -22.0, {}),
 'boss_armor_clang_1': ("Shot striking the armoured hull of a giant construction robot: heavy hollow metal clang with a short boom", 0.9, -19.0, {}),
 'boss_armor_clang_2': ("Big thick steel plate struck hard, deep resonant clonk of a huge machine's armour", 0.9, -19.0, {}),
 # ---- Fix-It Fund fireworks (systems/fixit_fund.gd)
 'fw_launch_1': ("Single small firework rocket launching: a whoosh with a rising whistle, distant, cartoon festival", 1.2, -24.0, {}),
 'fw_launch_2': ("Bottle rocket firework taking off with a thin climbing whistle and a fizz trail", 1.2, -24.0, {}),
 'fw_burst_1': ("A single firework bursting high in the sky: a bright pop and a sparkling crackle that fades", 1.6, -19.0, {}),
 'fw_burst_2': ("Firework shell exploding with a soft boom and a long glittering crackle, festive, distant", 1.6, -19.0, {}),
 'fw_burst_3': ("Small celebratory firework pop followed by crackling sparkles raining down", 1.6, -19.0, {}),
 # ---- wrench slam from the air (player.gd _slam_land -> combat.slam_wave)
 'slam_impact_1': ("A heavy wrench smashed down into a metal floor from a jump: deep thud, a ringing steel clang and a short shockwave whump, cartoon", 1.0, -15.0, {}),
 'slam_impact_2': ("Cartoon ground pound with a big spanner: a booming metal clonk, a dusty thump and a rattle of loose bolts", 1.0, -15.0, {}),
}

def make_blaster_variants():
    """three takes of blaster.ogg with a different colour each (pitch baked a little apart, a tilt of the tone, a
    hair more or less snap), levelled back to the original"""
    src = os.path.join(base.SFX, 'blaster.ogg')
    li0, _ = base.stats(src)
    takes = {
        'blaster_1': 'asetrate=44100*1.035,aresample=44100,treble=g=1.5:f=4000,bass=g=-1:f=150',
        'blaster_2': 'asetrate=44100*0.97,aresample=44100,treble=g=-1.5:f=5000,bass=g=1.2:f=180',
        'blaster_3': 'asetrate=44100*1.012,aresample=44100,equalizer=f=1800:t=q:w=1.2:g=1.5,highpass=f=120,alimiter=limit=0.9:attack=1:release=30:level=disabled',
    }
    for n, af in takes.items():
        wav = f'{base.TMP}/{n}.wav'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, '-af', af, wav], check=True)
        li, pk = base.stats(wav)
        gain = min(li0 - li, -0.5 - pk)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-af', f'volume={gain:.2f}dB', '-c:a', 'libvorbis',
                        '-q:a', '5', '-map_metadata', '-1', os.path.join(base.SFX, n + '.ogg')], check=True)
        print(n, f'in={li:.1f} -> {li0:.1f} (gain {gain:.1f})')

if __name__ == '__main__':
    if '--blaster' in sys.argv:
        make_blaster_variants(); sys.exit()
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
