extends RefCounted
## idle367: late file. Enemies look alive before and between fights (level/idle367/; `--no-idle367` off).
## `--idle367-log=<dir>/<tag>` adds the dev logger (idle367_log.gd, on the root so it outlives reloads).

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--idle367-log=")) and root.get_node_or_null("Idle367Log") == null:
		var g: Node = load("res://scripts/level/idle367/idle367_log.gd").new(); g.name = "Idle367Log"; root.add_child.call_deferred(g)
	# dev: `--idle367-seed=N` pins the global RNG once the level is built (after blob262 re-randomizes it), for paired runs
	for a in args:
		if String(a).begins_with("--idle367-seed="):
			var sd := int(String(a).substr(15))
			(Engine.get_main_loop() as SceneTree).process_frame.connect(func(): seed(sd), CONNECT_ONE_SHOT)
	if args.has("--no-idle367"): return
	var p := "res://scripts/level/idle367/idle367.gd"
	if ResourceLoader.exists(p):
		var n: Node = load(p).new(); n.name = "Idle367"; L.add_child(n)
