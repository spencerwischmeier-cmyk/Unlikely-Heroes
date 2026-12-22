extends RefCounted
## pad499: late file, dev only: `--pad499-probe` (the piece itself is scripts/level/pad499/, called by pad498, camera_rig and mouse266).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pad499-probe"):
			var p: Node = load("res://scripts/level/pad499/pad499_probe.gd").new(); p.name = "Pad499Probe"; L.add_child(p)
