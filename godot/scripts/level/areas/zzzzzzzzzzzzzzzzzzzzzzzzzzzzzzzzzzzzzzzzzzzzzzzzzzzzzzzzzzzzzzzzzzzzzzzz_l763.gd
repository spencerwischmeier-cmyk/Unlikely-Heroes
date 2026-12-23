extends RefCounted
## l763: late file. Townsfolk after the boss (scripts/level/l763/). `--l763-log=<out>` = the free-roam logger (l763_log.gd).

static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--l763-log=")):
		var g: Node = load("res://scripts/level/l763/l763_log.gd").new(); g.name = "L763Log"; L.add_child(g)
	if OS.get_cmdline_user_args().has("--l883-odds"):
		var o: Node = load("res://scripts/level/l827/l883_odds.gd").new(); o.name = "L883Odds"; L.add_child(o)
