extends RefCounted
## mem319: late file. Memory footprint (level/mem319/). `--mem319-log=<s>[,<s>]` adds the logger, `--mem319-faces-check` the faces proof.

static func build(L) -> void:
	var root: Node = L.get_tree().root
	for a in OS.get_cmdline_user_args():
		if (a.begins_with("--mem319-log") or a.begins_with("--mem319-wait-frames")) and not root.has_node("Mem319Log"):
			var n: Node = load("res://scripts/level/mem319/mem319_log.gd").new(); n.name = "Mem319Log"; root.add_child.call_deferred(n)
		if a.begins_with("--mem319-faces-check") and not root.has_node("Mem319Check"):
			var c: Node = load("res://scripts/level/mem319/mem319_check.gd").new(); c.name = "Mem319Check"; root.add_child.call_deferred(c)
