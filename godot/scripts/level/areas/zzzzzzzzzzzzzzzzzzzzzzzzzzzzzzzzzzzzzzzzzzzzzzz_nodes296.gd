extends RefCounted
## nodes296: late file. Node count in a long session (level/nodes296/). `--nodes296-census[=secs]` adds the census,
## `--nodes296-pop-check` the Dodger rating overlap check.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--nodes296-census" or a.begins_with("--nodes296-census="):
			var n: Node = load("res://scripts/level/nodes296/nodes296_census.gd").new(); n.name = "Nodes296Census"; L.get_tree().root.add_child.call_deferred(n)
		if a == "--nodes296-pop-check":
			var c: Node = load("res://scripts/level/nodes296/nodes296_pop_check.gd").new(); c.name = "Nodes296PopCheck"; L.get_tree().root.add_child.call_deferred(c)
