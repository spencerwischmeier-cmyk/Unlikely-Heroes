extends RefCounted
## pad501: late file, dev only: `--pad501-probe` (scripts/level/pad501/pad501_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad501-probe"):
			var p: Node = load("res://scripts/level/pad501/pad501_probe.gd").new(); p.name = "Pad501Probe"; L.add_child(p)
