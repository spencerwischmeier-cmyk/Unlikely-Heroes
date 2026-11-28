# Crew Chief mini-boss theme (ElevenLabs music) -> godot/audio/music/boss_chief.ogg + its loop point in loops.json.
# Uses the panic pass's plan / loop baking (art/music_panic.py): intro -> A -> B -> A' -> tail, about 80 s,
# looped from the downbeat of A, levelled like the combat layers (-14.5 LUFS static gain).
#   python3 art/music_chief.py gen     generate (cached mp3, never re-bought unless deleted)
#   python3 art/music_chief.py loop    bake the seamless loop and write the ogg
import sys, music_panic as mp

mp.COMBAT['boss_chief'] = (
    168, "Bb major", ["brassy cartoon work-crew march", "oom-pah tuba bass", "punchy trombone and trumpet stabs",
                      "marching snare and bass drum", "clanking wrench and anvil percussion", "factory whistle blasts"],
    "the foreman's whistle: brass shouts orders back and forth over a stomping snare, urgent and comedic")
mp.AREAS.update(mp.COMBAT)
mp.GLOBAL_POS = [s for s in mp.GLOBAL_POS if s not in ("panic", "chaotic emergency")] + ["mini-boss fight", "march"]

if __name__ == '__main__':
    (mp.gen if sys.argv[1] == 'gen' else mp.loop)('boss_chief')
