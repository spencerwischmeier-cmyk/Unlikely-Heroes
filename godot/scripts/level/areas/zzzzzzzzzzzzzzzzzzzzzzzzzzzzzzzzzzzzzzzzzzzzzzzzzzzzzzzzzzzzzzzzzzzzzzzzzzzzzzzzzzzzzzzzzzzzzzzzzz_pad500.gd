extends RefCounted
## pad500: late file, dev only: `--pad500-probe` (the piece itself is scripts/level/pad500/pad500.gd, called where each thing happens).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad500-probe"):
			var p: Node = load("res://scripts/level/pad500/pad500_probe.gd").new(); p.name = "Pad500Probe"; L.add_child(p)
