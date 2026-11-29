"""Sounds for the second 2026-11-29 feature pass: bot hit reactions and deaths (chars/hit_react.gd, hr_*) and
the Market Terrace (level/terrace/terrace_audio.gd, rooftop_run.gd: mk_*). Same pipeline as
art/sfx_new_features.py (ElevenLabs sound-generation -> trimmed, loudness-levelled mono ogg, vorbis q5), cached
in its own TMP. Targets were picked with art/loudness_audit.py against the families each one plays next to
(bot_die / chars_bot_break / bounce_pad ~ -14 LUFS, os_* one-shots and grind_loop ~ -20, beds ~ -21..-27).
Names starting hr_ / mk_ are muted by `--no-new-sfx2` (snd.gd NEW_SFX2); callers fall back to what they had.
   python3 art/sfx_new_features2.py [names...]"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_new_features as base

base.TMP = '/tmp/claude-0/el/new_features2'
base.COST = f'{base.TMP}/cost.json'
os.makedirs(base.TMP, exist_ok=True)
L = {'loop': True}
base.FX = {
 # ---- hit reactions (chars/hit_react.gd)
 'hr_panel_pop_1': ("A bent metal panel popping off a small robot and clanking once on the ground, tinny sheet metal clank", 0.6, -16.0, {}),
 'hr_panel_pop_2': ("Loose sheet metal plate snapping off with a spring ping and a hollow tin clatter", 0.6, -16.0, {}),
 'hr_panel_pop_3': ("Rivets popping and a thin steel cover plate clanging off a machine, short", 0.6, -16.0, {}),
 'hr_sputter_1': ("Damaged little robot sputtering: a short electric spark crackle and a coughing motor stutter", 0.6, -20.0, {}),
 'hr_sputter_2': ("Brief electrical short crackle, tiny sparks snapping from a broken wire", 0.5, -20.0, {}),
 'hr_sputter_3': ("Small broken engine hiccup, a sputtering pop pop and a fizz of sparks", 0.6, -20.0, {}),
 'hr_topple_1': ("A boxy metal robot toppling over stiffly and landing flat with a heavy hollow metal thud", 0.9, -15.0, {}),
 'hr_topple_2': ("Heavy metal machine tipping over and crashing onto stone, dull clunk with a rattle of loose parts", 0.9, -15.0, {}),
 'hr_spinout_1': ("Broken robot spinning out of control, servo motor whirring and winding down with scraping skids", 1.0, -17.0, {}),
 'hr_spinout_2': ("Cartoon wind-down whir of a toy robot spinning in circles until it stops, ratcheting gears", 1.0, -17.0, {}),
 'hr_popapart_1': ("Small robot bursting apart, springy pop and bolts and springs scattering with tinkling clatter, cartoon", 0.8, -15.0, {}),
 'hr_popapart_2': ("Cartoon boing pop of a machine coming apart, spring twang and nuts and screws raining down", 0.8, -15.0, {}),
 'hr_launch_1': ("Robot flung through the air by a huge hit: fast tumbling whoosh with metal parts rattling", 0.8, -16.0, {}),
 'hr_launch_2': ("Big airborne whoosh of a heavy object spinning past, with a clanky metal rattle", 0.8, -16.0, {}),
 'hr_hornet_drop_1': ("Small flying drone dying: buzzing rotor cuts out with a sad descending whine, then a crunch", 1.1, -17.0, {}),
 'hr_hornet_drop_2': ("Insect-like robot drone engine choking off mid-air, a falling whistle and a metal crunch", 1.1, -17.0, {}),
 'hr_ledge_fall_1': ("Cartoon falling whistle, long descending tone of something dropping down a deep drop, with a tiny robot squeal", 1.6, -17.0, {}),
 'hr_ledge_fall_2': ("Little panicked robot beeping a falling wail, descending pitch slide as it falls far away", 1.6, -17.0, {}),
 # ---- Market Terrace (level/terrace/terrace_audio.gd)
 'mk_market_bed': ("Open air market background, no voices: wooden crates set down, cloth rustling, cups clinking, distant cart wheels, light clatter, steady loop", 8.0, -23.0, L),
 'mk_wind_canvas': ("Breeze through paper parasols and string bunting flags, soft fabric flutter and flapping, gentle wind, loop", 6.0, -22.0, L),
 'mk_stall_1': ("Market stall: a brass hand scale clinks as weights are set on it", 0.8, -20.0, {}),
 'mk_stall_2': ("Wooden fruit crate dropped onto a stall table with a hollow knock", 0.6, -20.0, {}),
 'mk_stall_3': ("Coins tipped into a tin cash box, metallic jingle", 0.8, -20.0, {}),
 'mk_stall_4': ("Ceramic tea cups and saucers clinking as they are stacked", 0.8, -20.0, {}),
 'mk_stall_5': ("Canvas stall awning rolled down with a rattle of wooden rings", 1.0, -20.0, {}),
 'mk_kettle': ("Copper tea kettle whistle on a stove rising to a shrill whistle then dying down as it is lifted", 3.0, -18.0, {}),
 'mk_lantern_clink_1': ("Distant glass lanterns knocking together in the breeze, soft clink", 0.8, -21.0, {}),
 'mk_lantern_clink_2': ("Small brass lantern swinging and tapping against a pole, gentle tink tink", 0.8, -21.0, {}),
 'mk_lantern_clink_3': ("A string of tin lanterns clinking softly in the wind, far away", 1.0, -21.0, {}),
 'mk_awning_boing_1': ("Bouncing on a taut canvas awning stretched like a drum: a deep springy canvas thump with coil springs creaking", 0.7, -14.0, {}),
 'mk_awning_boing_2': ("Trampoline-like taut fabric boing, a heavy body landing on tight canvas, fabric snap and spring stretch", 0.7, -14.0, {}),
 'mk_awning_boing_3': ("Deep drum-skin thoom of tight canvas launching someone upward, with a brass spring twang", 0.7, -14.0, {}),
 'mk_lantern_jingle': ("Many small lanterns jingling and swinging on a rope as something slides along it, tinkling glass and brass, loop", 3.0, -20.0, L),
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
