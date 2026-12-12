extends RefCounted
## spawn304: enemy spawns cost nothing on the frame (scripts/level/spawn304/). `--no-spawn304` = off.
## `--spawn304-log` adds the spawn cost logger (test-only) on the tree root.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	if a.has("--spawn304-log") and root.get_node_or_null("Spawn304Log") == null:
		var g: Node = load("res://scripts/level/spawn304/spawn304_log.gd").new(); g.name = "Spawn304Log"
		load("res://scripts/level/spawn304/spawn304_log.gd").me = g
		root.add_child.call_deferred(g)
	# KEEP at load: phones / web (no spike294 prewarm there) and headless (threaded loads lose meshes in the dummy renderer)
	# load the enemy models now, behind the loading screen, instead of in the first bot's spawn frame mid-fight
	var S = load("res://scripts/level/spawn304/spawn304.gd")
	if S.ON and (DisplayServer.get_name() == "headless" or preload("res://scripts/device.gd").tier() != "pc") and not a.has("--no-s304-load"):
		for p in S.paths(): S.scene(p)
	# WARM: PC renderer only (the dummy headless renderer has no pipelines; phones / web keep their own budget)
	if load("res://scripts/level/spawn304/spawn304.gd").ON and DisplayServer.get_name() != "headless" and preload("res://scripts/device.gd").tier() == "pc" and not a.has("--no-s304-warm"):
		var w: Node = load("res://scripts/level/spawn304/spawn304.gd").new(); w.name = "Spawn304Warm"
		root.add_child.call_deferred(w)   # (on the root, not the level: the level's scans and the static batcher must never see the templates)
