extends RefCounted
## fx498: late file. Only the per-effect cost probe (`--fx498-probe[=<secs>] [--fx498-quit]`, fx498_probe.gd); the budget
## itself is called from fx.gd.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--fx498-probe" or a.begins_with("--fx498-probe="):
			var p: Node = load("res://scripts/level/fx498/fx498_probe.gd").new(); p.name = "Fx498Probe"; L.add_child(p)
