extends RefCounted
## g648, g649: late file, dev only. `--g648-probe=<tsv>` lists every window with a room behind it and what covers it
## (scripts/level/g648/g648_probe.gd); `--g649-level=<dir>` takes stills of Dodger in the level (scripts/level/g649/g649_level.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g648-probe="):
			var t: Node = load("res://scripts/level/g648/g648_probe.gd").new(); t.name = "G648Probe"; L.add_child(t)
		elif a.begins_with("--g649-level="):
			var d: Node = load("res://scripts/level/g649/g649_level.gd").new(); d.name = "G649Level"; L.add_child(d)
