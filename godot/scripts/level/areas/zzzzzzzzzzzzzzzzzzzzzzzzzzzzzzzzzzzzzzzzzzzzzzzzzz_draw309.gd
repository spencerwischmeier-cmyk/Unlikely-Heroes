extends RefCounted
## draw309: late file. Draw calls and visible objects per frame (level/draw309/). `--draw309-log[=secs]` adds the logger.

static func build(L) -> void:
	var root: Node = L.get_tree().root
	for a in OS.get_cmdline_user_args():
		if (a == "--draw309-log" or a.begins_with("--draw309-log=")) and not root.has_node("Draw309Log"):
			var n: Node = load("res://scripts/level/draw309/draw309_log.gd").new(); n.name = "Draw309Log"; root.add_child.call_deferred(n)
		if (a == "--draw309-check" or a.begins_with("--draw309-check=")) and not root.has_node("Draw309Check"):
			var c: Node = load("res://scripts/level/draw309/draw309_check.gd").new(); c.name = "Draw309Check"; root.add_child.call_deferred(c)
