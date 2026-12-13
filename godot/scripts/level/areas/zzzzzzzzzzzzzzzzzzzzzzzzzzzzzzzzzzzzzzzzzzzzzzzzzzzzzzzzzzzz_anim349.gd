extends RefCounted
## anim349: late file. Nobody but Vesk snaps, slides or T-poses (level/anim349/; `--no-anim349` off).
## `--anim349-log=<dir>/<tag>` adds the dev logger (anim349_log.gd).

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--anim349-log=")) and root.get_node_or_null("Anim349Log") == null:
		var g: Node = load("res://scripts/level/anim349/anim349_log.gd").new(); g.name = "Anim349Log"; L.add_child(g)
	if args.has("--no-anim349"): return
	var p := "res://scripts/level/anim349/anim349.gd"
	if ResourceLoader.exists(p):
		var n: Node = load(p).new(); n.name = "Anim349"; L.add_child(n)
