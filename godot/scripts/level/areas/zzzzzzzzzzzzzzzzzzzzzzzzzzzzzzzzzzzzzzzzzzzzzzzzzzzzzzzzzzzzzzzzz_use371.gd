extends RefCounted
## use371: late file. Citizens use the props around them (level/use371/; `--no-use371` off).
## Dev: `--use371-log=<dir>/<tag>` adds the logger, `--use371-test` the yield check, `--use371-debug` prints spots and picks.

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--use371-log=")) and root.get_node_or_null("Use371Log") == null:
		var g: Node = load("res://scripts/level/use371/use371_log.gd").new(); g.name = "Use371Log"; root.add_child.call_deferred(g)
	if args.has("--use371-test"):
		var tst: Node = load("res://scripts/level/use371/use371_test.gd").new(); tst.name = "Use371Test"; L.add_child(tst)
	if args.has("--no-use371"): return
	var n: Node = load("res://scripts/level/use371/use371.gd").new(); n.name = "Use371"; L.add_child(n)
