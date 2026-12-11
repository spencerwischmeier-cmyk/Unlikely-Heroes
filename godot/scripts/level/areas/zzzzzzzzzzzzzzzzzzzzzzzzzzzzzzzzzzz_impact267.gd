extends RefCounted
## impact267: late file. Hit impact consistency (scripts/level/impact267/; the tuning sits behind the one-line
## hooks in fx.gd and pad.gd, `--no-impact267` = off). `--impact267-log[=out]` = the impact logger.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--impact267-log")):
		var g: Node = load("res://scripts/level/impact267/impact267_log.gd").new(); g.name = "Impact267Log"; L.add_child(g)
	var n: Node = load("res://scripts/level/impact267/impact267.gd").new(); n.name = "Impact267"; L.add_child(n)
