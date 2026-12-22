extends RefCounted
## reload410: a second play-through after Quit to Title is the same as the first (scripts/level/reload410/reload410.gd
## lists the fixes; `--no-reload410` turns them off). `--reload410-test` adds the census driver
## (scripts/level/reload410/reload410_census.gd) to the tree root, once.
static func build(L) -> void:
	var C = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/reload410/reload410_census.gd")
	if C == null or not C.on_args(): return
	var root: Window = (L as Node).get_tree().root
	if root.get_node_or_null("Reload410Census") != null: return
	var n: Node = load("res://scripts/level/reload410/reload410_census.gd").new(); n.name = "Reload410Census"
	root.add_child.call_deferred(n)
