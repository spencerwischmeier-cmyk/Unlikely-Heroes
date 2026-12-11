extends RefCounted
## find290: late file. The collection beat of the finds (scripts/level/find290/). `--no-find290` = off (the fixes of find290.gd);
## `--find290-log[=out]` = the per-find beat probe.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--find290-shots=")):
		var h: Node = load("res://scripts/level/find290/find290_shots.gd").new(); h.name = "Find290Shots"; L.add_child(h)
	if a.any(func(x): return String(x).begins_with("--find290-log")):
		var g: Node = load("res://scripts/level/find290/find290_probe.gd").new(); g.name = "Find290Probe"; L.add_child(g)
