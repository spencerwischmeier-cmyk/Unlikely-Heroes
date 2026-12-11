extends RefCounted
## sil286: enemies stand out from the scenery (scripts/level/sil286/). Late file.
## `--no-sil286` leaves the enemy material tweaks out; `--sil286-probe=<dir>` saves contrast stills from the fight camera (dev).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sil286-probe="):
			var p: Node = load("res://scripts/level/sil286/sil286_probe.gd").new(); p.name = "Sil286Probe"
			L.add_child(p)
