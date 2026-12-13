extends RefCounted
## padnav348: late file. Every menu works with only the pad or only the keyboard (level/padnav348/;
## `--no-padnav348` off). `--padnav348-audit=<dir>/<tag>` adds the dev audit (padnav348_audit.gd), which moves to the
## scene root so it lives through QUIT TO TITLE (one only: the reloaded level doesn't add a second).

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--padnav348-audit=")) and root.get_node_or_null("Padnav348Audit") == null:
		var g: Node = load("res://scripts/level/padnav348/padnav348_audit.gd").new(); g.name = "Padnav348Audit"; L.add_child(g)
	if args.has("--no-padnav348"): return
	var p := "res://scripts/level/padnav348/padnav348.gd"
	if ResourceLoader.exists(p):
		var n: Node = load(p).new(); n.name = "Padnav348"; L.add_child(n)
