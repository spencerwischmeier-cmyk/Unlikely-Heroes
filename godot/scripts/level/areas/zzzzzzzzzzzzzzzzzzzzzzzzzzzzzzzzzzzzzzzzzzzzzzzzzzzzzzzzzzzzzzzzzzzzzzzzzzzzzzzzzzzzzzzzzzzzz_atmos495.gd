extends RefCounted
## atmos495: late file. Environment and atmosphere round 8, the far view (scripts/level/atmos495/atmos495.gd has the list).
## `--no-atmos495` = off (also `--no-atmos495-<part>`). `--atmos495-shots=<dir>` = survey stills (atmos495_shots.gd, dev).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-atmos495") and ResourceLoader.exists("res://scripts/level/atmos495/atmos495.gd"):
		var n: Node = load("res://scripts/level/atmos495/atmos495.gd").new(); n.name = "Atmos495"; n.set("L", L); L.add_child(n)
	for a in args:
		if a.begins_with("--atmos495-shots="):
			var sh: Node = load("res://scripts/level/atmos495/atmos495_shots.gd").new(); sh.name = "Atmos495Shots"; sh.set("L", L)
			sh.set("dir", a.get_slice("=", 1)); L.add_child(sh)
