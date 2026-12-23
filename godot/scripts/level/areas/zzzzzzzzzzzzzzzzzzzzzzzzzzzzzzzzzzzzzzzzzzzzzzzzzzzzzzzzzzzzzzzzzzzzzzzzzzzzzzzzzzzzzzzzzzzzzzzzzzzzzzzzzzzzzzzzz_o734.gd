extends RefCounted
## o734: late file. Static physics bodies per area and what they cost (level/o734/). `--o734-log` adds the logger.

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--o734-log"):
		var n: Node = load("res://scripts/level/o734/o734_log.gd").new(); n.name = "O734Log"; L.get_tree().root.add_child.call_deferred(n)
