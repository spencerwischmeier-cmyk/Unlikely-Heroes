extends RefCounted
## f758: lens distance along the traversal routes, only with `--f758` (scripts/level/f758/).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f758"): L.add_child((load("res://scripts/level/f758/f758_probe.gd") as Script).new()); return
