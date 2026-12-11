extends RefCounted
## vis243: visual pass 3 items B and E (see scripts/level/vis243/vis243.gd). `--no-vis243` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-vis243"): return
	var n: Node = load("res://scripts/level/vis243/vis243.gd").new(); n.name = "Vis243"; n.L = L; L.add_child(n)
