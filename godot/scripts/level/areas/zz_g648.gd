extends RefCounted
## g648: late file, dev only. `--g648-probe=<tsv>` lists every window with a room behind it and what covers it (scripts/level/g648/g648_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g648-probe="):
			var t: Node = load("res://scripts/level/g648/g648_probe.gd").new(); t.name = "G648Probe"; L.add_child(t)
