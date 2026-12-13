extends RefCounted
## cam331: late file. Camera vs moving things (scripts/level/cam331/). `--cam331-log[=secs]` = the per-frame mover logger
## (test-only, quits after secs). The runtime fixes are behind `--no-cam331`.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam331-log"):
			var d: Node = load("res://scripts/level/cam331/cam331_log.gd").new(); d.name = "Cam331Log"; L.add_child(d)
			break
