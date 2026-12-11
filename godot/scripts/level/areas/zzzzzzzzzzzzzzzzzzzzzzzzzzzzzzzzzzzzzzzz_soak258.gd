extends RefCounted
## soak258: late file. `--soak258[=<game minutes>]` adds the long-session soak driver and logger to the tree root
## (once: it outlasts quit-to-title + Continue). Fixes for what it found live at their sources (see the report).

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--soak258" or a.begins_with("--soak258="):
			var root: Node = L.get_tree().root if L.is_inside_tree() else Engine.get_main_loop().root
			if root.get_node_or_null("Soak258") == null:
				var n: Node = load("res://scripts/level/soak258/soak258.gd").new(); n.name = "Soak258"
				root.add_child.call_deferred(n)
