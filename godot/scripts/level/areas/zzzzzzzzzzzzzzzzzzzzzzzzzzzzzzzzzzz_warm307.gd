extends RefCounted
## warm307: the first use of every effect is as smooth as the second (scripts/level/warm307/). `--no-warm307` = off.
## `--warm307-log` adds the first-draw logger (test-only) on the tree root.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	if a.has("--warm307-log") and root.get_node_or_null("Warm307Log") == null:
		var g: Node = load("res://scripts/level/warm307/warm307_log.gd").new(); g.name = "Warm307Log"
		root.add_child.call_deferred(g)
	if a.has("--w307-tour") and root.get_node_or_null("Warm307Tour") == null:
		var t: Node = load("res://scripts/level/warm307/warm307_tour.gd").new(); t.name = "Warm307Tour"
		root.add_child.call_deferred(t)
