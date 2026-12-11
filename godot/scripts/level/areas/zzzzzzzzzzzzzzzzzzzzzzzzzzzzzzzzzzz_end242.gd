extends RefCounted
## end242: late file. After the Crane Bot: the end-of-level flow (scripts/level/end242/end242.gd). `--no-end242` = off;
## `--end242-log[=out]` = the timeline from the boss fight to free roam after the outro (end242_log.gd).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--end242-log")):
		var g: Node = load("res://scripts/level/end242/end242_log.gd").new(); g.name = "End242Log"; L.add_child(g)
	if a.has("--no-end242") or not ResourceLoader.exists("res://scripts/level/end242/end242.gd"): return
	var n: Node = load("res://scripts/level/end242/end242.gd").new(); n.name = "End242"; L.add_child(n)
