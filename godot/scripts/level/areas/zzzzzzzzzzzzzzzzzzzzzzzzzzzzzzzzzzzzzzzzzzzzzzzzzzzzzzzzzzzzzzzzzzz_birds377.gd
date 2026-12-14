extends RefCounted
## birds377: late file (after sitlean373's). Level 1's birds behave like birds (level/birds377/; `--no-birds377` off).
## Dev: `--birds377-log=<dir>/<tag>` adds the logger, `--birds377-drive` the bird-visit driver,
## `--birds377-scan=<file>` the perch scan, `--birds377-shots=<dir>` stills.

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--birds377-log=")) and root.get_node_or_null("Birds377Log") == null:
		var g: Node = load("res://scripts/level/birds377/birds377_log.gd").new(); g.name = "Birds377Log"; root.add_child.call_deferred(g)
	if args.has("--birds377-drive") and root.get_node_or_null("Birds377Drive") == null:
		var d: Node = load("res://scripts/level/birds377/birds377_drive.gd").new(); d.name = "Birds377Drive"; root.add_child.call_deferred(d)
	if args.any(func(a): return String(a).begins_with("--birds377-scan=")) and root.get_node_or_null("Birds377Scan") == null:
		var sc: Node = load("res://scripts/level/birds377/birds377_scan.gd").new(); sc.name = "Birds377Scan"; root.add_child.call_deferred(sc)
	if args.any(func(a): return String(a).begins_with("--birds377-shots=")) and root.get_node_or_null("Birds377Shots") == null:
		var sh: Node = load("res://scripts/level/birds377/birds377_shots.gd").new(); sh.name = "Birds377Shots"; root.add_child.call_deferred(sh)
	if args.has("--no-birds377"): return
	var n: Node = load("res://scripts/level/birds377/birds377.gd").new(); n.name = "Birds377"; L.add_child(n)
