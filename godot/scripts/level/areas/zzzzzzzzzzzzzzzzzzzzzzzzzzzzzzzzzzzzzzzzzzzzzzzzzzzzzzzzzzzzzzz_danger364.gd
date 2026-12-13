extends RefCounted
## danger364: late file. Citizens react believably when danger is near (level/danger364/; `--no-danger364` off).
## `--danger364-log=<dir>/<tag>` adds the dev logger (danger364_log.gd, on the root so it outlives reloads).

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--danger364-log=")) and root.get_node_or_null("Danger364Log") == null:
		var g: Node = load("res://scripts/level/danger364/danger364_log.gd").new(); g.name = "Danger364Log"; root.add_child.call_deferred(g)
	if args.has("--no-danger364"): return
	var p := "res://scripts/level/danger364/danger364.gd"
	if ResourceLoader.exists(p):
		var n: Node = load(p).new(); n.name = "Danger364"; L.add_child(n)
