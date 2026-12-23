extends RefCounted
## sitlean373: late file (after use371's). Citizens sit on benches and lean on rails (level/sitlean373/;
## `--no-sitlean373` off). Dev: `--sitlean373-log=<dir>/<tag>` adds the logger, `--sitlean373-debug` prints seats.

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--sitlean373-log=")) and root.get_node_or_null("SitLean373Log") == null:
		var g: Node = load("res://scripts/level/sitlean373/sitlean373_log.gd").new(); g.name = "SitLean373Log"; root.add_child.call_deferred(g)
	if args.any(func(a): return String(a).begins_with("--sitlean373-shots=")):
		var sh: Node = load("res://scripts/level/sitlean373/sitlean373_shots.gd").new(); sh.name = "SitLean373Shots"; L.add_child(sh)
	if args.has("--no-sitlean373") or args.has("--no-use371"): return
	var n: Node = load("res://scripts/level/sitlean373/sitlean373.gd").new(); n.name = "SitLean373"; L.add_child(n)
	if args.has("--l1083-probe"): root.add_child.call_deferred(load("res://scripts/level/l1083/l1083_probe.gd").new())
