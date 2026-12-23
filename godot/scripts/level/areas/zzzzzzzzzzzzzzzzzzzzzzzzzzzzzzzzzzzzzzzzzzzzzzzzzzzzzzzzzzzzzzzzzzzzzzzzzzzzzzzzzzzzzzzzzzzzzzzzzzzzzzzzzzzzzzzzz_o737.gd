extends RefCounted
## o737: late file. The voice level logger (level/o737/), only with `--o737-log[=secs]`.

static func build(L) -> void:
	var root: Node = L.get_tree().root
	for a in OS.get_cmdline_user_args():
		if (a == "--o737-log" or a.begins_with("--o737-log=")) and not root.has_node("O737Log"):
			var n: Node = load("res://scripts/level/o737/o737_log.gd").new(); n.name = "O737Log"; root.add_child.call_deferred(n)
