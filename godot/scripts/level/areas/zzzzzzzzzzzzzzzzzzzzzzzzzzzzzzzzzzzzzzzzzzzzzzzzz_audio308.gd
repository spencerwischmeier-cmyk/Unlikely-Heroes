extends RefCounted
## audio308: late file. Audio cost and voice count (level/audio308/). Parks looping 3D sounds that are out of range
## (`--no-audio308` turns it off); `--audio308-log[=secs]` adds the logger.

static func build(L) -> void:
	var root: Node = L.get_tree().root
	if load("res://scripts/level/audio308/audio308.gd").ON and not root.has_node("Audio308"):
		var p: Node = load("res://scripts/level/audio308/audio308.gd").new(); p.name = "Audio308"; root.add_child.call_deferred(p)
	for a in OS.get_cmdline_user_args():
		if (a == "--audio308-log" or a.begins_with("--audio308-log=")) and not root.has_node("Audio308Log"):
			var n: Node = load("res://scripts/level/audio308/audio308_log.gd").new(); n.name = "Audio308Log"; root.add_child.call_deferred(n)
