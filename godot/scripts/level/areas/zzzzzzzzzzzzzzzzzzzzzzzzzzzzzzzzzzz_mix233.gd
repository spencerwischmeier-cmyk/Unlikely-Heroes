extends RefCounted
## mix233: late file. Sound mix after the new layers (scripts/level/mix233/mix233.gd). `--no-mix233` = off;
## `--mix233-log[=out]` = the per-zone mix estimate (mix233_log.gd).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--mix233-log")):
		var g: Node = load("res://scripts/level/mix233/mix233_log.gd").new(); g.name = "Mix233Log"; L.add_child(g)
	if a.any(func(x): return String(x).begins_with("--mix496-log=")): L.add_child(load("res://scripts/level/mix496/mix496_log.gd").new())
	if a.has("--no-mix233") or not ResourceLoader.exists("res://scripts/level/mix233/mix233.gd"): return
	var n: Node = load("res://scripts/level/mix233/mix233.gd").new(); n.name = "Mix233"; L.add_child(n)
