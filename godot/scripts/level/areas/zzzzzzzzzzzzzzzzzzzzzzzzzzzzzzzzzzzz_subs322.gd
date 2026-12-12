extends RefCounted
## subs322: late file. Subtitles easy to read (scripts/level/subs322/). `--subs322-log[=out]` = the line logger,
## `--subs322-table[=out]` = every scripted line measured (quits). The runtime fixes live in hud.gd / snd.gd
## behind `--no-subs322`.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--subs322-log")):
		var g: Node = load("res://scripts/level/subs322/subs322_log.gd").new(); g.name = "Subs322Log"; L.add_child(g)
	if a.any(func(x): return String(x).begins_with("--subs322-table")):
		var s: Node = load("res://scripts/level/subs322/subs322_table.gd").new(); s.name = "Subs322Table"; L.add_child(s)
