extends RefCounted
## blob262: same level dressing every launch. The look/scatter scripts place grass, leaf clumps, scrap, petals,
## pickups and props with the global randf(), which Godot seeds randomly at boot, so every launch dressed the
## level differently (some draws landing pieces in the air). begin() pins the global RNG just before the level
## builds and end() re-randomizes it after, so fights, crowds and barks stay varied. Runs that pin the seed
## themselves (--seed=N and the tests in game.gd) keep theirs. `--no-blob262` turns it off.
const SEED := 262

static func begin() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--no-blob262" or a.begins_with("--seed=") or a in ["--cam92-test", "--crowd123-test", "--react71-test", "--inter101-test", "--weapon-test"]: return false
	seed(SEED)
	return true

static func end(on: bool) -> void:
	if on: randomize()
