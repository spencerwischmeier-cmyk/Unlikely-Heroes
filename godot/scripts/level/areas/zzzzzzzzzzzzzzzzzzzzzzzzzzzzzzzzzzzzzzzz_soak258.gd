extends RefCounted
## soak258: late file. Adds the per-scene cache drop (level/soak258/soak258_drop.gd: static caches emptied when the
## level leaves the tree, so Quit to Title + Continue doesn't keep the old scene's materials; `--no-soak258` skips it).
## `--soak258[=<game minutes>]` adds the long-session soak driver and logger to the tree root (once: it outlasts
## quit-to-title + Continue).

static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if not a.has("--no-soak258"):
		var d: Node = load("res://scripts/level/soak258/soak258_drop.gd").new(); d.name = "Soak258Drop"; L.add_child(d)
	for s in a:
		if s == "--soak258" or s.begins_with("--soak258="):
			var root: Node = L.get_tree().root if L.is_inside_tree() else Engine.get_main_loop().root
			if root.get_node_or_null("Soak258") == null:
				var n: Node = load("res://scripts/level/soak258/soak258.gd").new(); n.name = "Soak258"
				root.add_child.call_deferred(n)
	if a.has("--soak495-test"): var ts: Node = load("res://scripts/level/soak495/soak495_test.gd").new(); ts.name = "Soak495Test"; L.add_child(ts)
