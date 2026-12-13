extends RefCounted
## focus329: late file. Alt-tab and losing window focus on PC (level/focus329/focus329.gd; `--no-focus329` off).
## `--focus329-log=<situation>` adds the focus-loss logger (focus329_log.gd).

static func build(L) -> void:
	var F: Node = load("res://scripts/level/focus329/focus329.gd").new(); F.name = "Focus329"; L.add_child(F)
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--focus329-log=")):
		var G: Node = load("res://scripts/level/focus329/focus329_log.gd").new(); G.name = "Focus329Log"; L.add_child(G)
