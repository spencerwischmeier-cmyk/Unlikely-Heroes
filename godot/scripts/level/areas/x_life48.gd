extends RefCounted
## life48: ambient life for the Junkyard, Market Terrace and Roof Gardens (see scripts/level/life48/life48.gd).
## Late file, final coordinates. `--no-life48` leaves it all out.
const Life := preload("res://scripts/level/life48/life48.gd")
const Shots := "res://scripts/level/life48/life48_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--life48-shots=") or a.begins_with("--life48-cam="):
			var sh: Node = load(Shots).new(); sh.name = "Life48Shots"; sh.prefix = (a.substr(15) if a.begins_with("--life48-shots=") else "life48")
			L.add_child(sh); break
	if Life.on(): Life.build(L)
