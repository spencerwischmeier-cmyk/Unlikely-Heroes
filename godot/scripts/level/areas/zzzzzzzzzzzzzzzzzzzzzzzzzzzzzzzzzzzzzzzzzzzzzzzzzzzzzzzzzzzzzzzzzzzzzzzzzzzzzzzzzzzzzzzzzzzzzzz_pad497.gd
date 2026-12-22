extends RefCounted
## pad497: late file. Keyboard and mouse parity (scripts/level/pad497/). `--no-pad497` = off. Dev: `--pad497-probe=<parts>`.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad497-probe"):
			var p: Node = load("res://scripts/level/pad497/pad497_probe.gd").new(); p.name = "Pad497Probe"; L.add_child(p)
