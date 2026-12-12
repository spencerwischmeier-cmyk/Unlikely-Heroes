extends RefCounted
## phys303: late file. Physics cost per tick (level/phys303/). `--phys303-log[=secs]` adds the logger.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--phys303-log" or a.begins_with("--phys303-log="):
			var n: Node = load("res://scripts/level/phys303/phys303_log.gd").new(); n.name = "Phys303Log"; L.get_tree().root.add_child.call_deferred(n)
