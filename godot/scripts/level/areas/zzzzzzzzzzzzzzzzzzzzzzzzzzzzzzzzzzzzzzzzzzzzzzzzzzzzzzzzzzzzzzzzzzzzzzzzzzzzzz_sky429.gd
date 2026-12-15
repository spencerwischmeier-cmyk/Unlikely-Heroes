extends RefCounted
## sky429: late file. The sky and the far view stay alive and crisp on PC (scripts/level/sky429/sky429.gd has the list).
## `--no-sky429` leaves it all out. `--sky429-shots=<dir>` takes the far-view stills (sky429_shots.gd, dev).

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-sky429"):
		var path := "res://scripts/level/sky429/sky429.gd"
		if ResourceLoader.exists(path):
			var n: Node = load(path).new(); n.name = "Sky429"; n.set("L", L); L.add_child(n)
	for a in args:
		if a.begins_with("--sky429-shots="):
			var sh: Node = load("res://scripts/level/sky429/sky429_shots.gd").new(); sh.name = "Sky429Shots"; sh.set("L", L)
			sh.set("dir", a.get_slice("=", 1)); L.add_child(sh)
