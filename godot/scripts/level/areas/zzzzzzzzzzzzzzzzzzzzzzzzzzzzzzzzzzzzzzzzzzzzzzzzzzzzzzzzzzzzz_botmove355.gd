extends RefCounted
## botmove355: late file. Enemies move smoothly and with weight (level/botmove355/; `--no-botmove355` off).
## `--botmove355-log=<dir>/<tag>` adds the dev logger (botmove355_log.gd).

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	if args.any(func(a): return String(a).begins_with("--botmove355-log=")) and root.get_node_or_null("BotMove355Log") == null:
		var g: Node = load("res://scripts/level/botmove355/botmove355_log.gd").new(); g.name = "BotMove355Log"; root.add_child.call_deferred(g)
	if args.has("--no-botmove355"): return
	var p := "res://scripts/level/botmove355/botmove355.gd"
	if ResourceLoader.exists(p):
		var n: Node = load(p).new(); n.name = "BotMove355"; L.add_child(n)
