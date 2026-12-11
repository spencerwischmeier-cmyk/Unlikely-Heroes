extends RefCounted
## text264: late file. Player-facing text pass (scripts/level/text264/). `--text264-log[=out]` = the text logger;
## `--no-text264` = the runtime fit fixes off.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--text264-log")):
		var g: Node = load("res://scripts/level/text264/text264_log.gd").new(); g.name = "Text264Log"; L.add_child(g)
	if a.any(func(x): return String(x).begins_with("--text264-subs")):
		var s: Node = load("res://scripts/level/text264/text264_subs.gd").new(); s.name = "Text264Subs"; L.add_child(s)
	if a.has("--no-text264") or not ResourceLoader.exists("res://scripts/level/text264/text264.gd"): return
	var n: Node = load("res://scripts/level/text264/text264.gd").new(); n.name = "Text264"; L.add_child(n)
