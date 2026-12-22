extends RefCounted
## i676: late file, dev only: `--i676-probe` (scripts/level/i676/i676_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--i676-probe"):
			var p: Node = load("res://scripts/level/i676/i676_probe.gd").new(); p.name = "I676Probe"; L.add_child(p)
