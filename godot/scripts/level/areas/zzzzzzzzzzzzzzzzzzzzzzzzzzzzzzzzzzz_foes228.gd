extends RefCounted
## foes228: late file. Pre-fight life for the level 1 bots (patrols, hovering hornets, working crew, a "noticed you" beat):
## scripts/level/foes228/foes228.gd. `--no-foes228` leaves it out, `--foes228-log` prints the beat count,
## `--foes228-shots=<prefix>` saves dev stills.
const F := preload("res://scripts/level/foes228/foes228.gd")

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes228-shots="):
			var S: Node = load("res://scripts/level/foes228/foes228_shots.gd").new(); S.name = "Foes228Shots"; L.add_child(S)
	if F.off: return
	var n: Node = F.new(); n.name = "Foes228"; L.add_child(n)
