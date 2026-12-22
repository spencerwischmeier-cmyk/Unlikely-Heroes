extends RefCounted
## i678: `--i678-probe` (dev) checks the quick flickers under reduced flashing, then quits (scripts/level/i678/).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--i678-probe"): return
	var n: Node = load("res://scripts/level/i678/i678_probe.gd").new(); n.name = "I678Probe"; L.add_child(n)
