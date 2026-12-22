extends RefCounted
## card94 (late area file): only wires the still tool `--card94-shots=<prefix>[,only=a,b]`. The effect fixes live
## in scripts/level/card94/card94.gd and at each effect; `--no-card94` turns them all off.
const Shots := "res://scripts/level/card94/card94_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--card94-shots="):
			var sh: Node = load(Shots).new(); sh.name = "Card94Shots"; sh.arg = a.substr(15)
			L.add_child(sh); break
