extends RefCounted
## arena406: fight arenas read clearly at a glance (scripts/level/arena406/). Late file. `--no-arena406` turns it off.
## Dev: `--arena406-seen[=<file>]` / `--arena406-census[=<file>]` (arena406_log.gd).
static func build(L) -> void:
	var A := preload("res://scripts/level/arena406/arena406.gd")
	A.tidy(L)
	A.solid(L)
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return x.begins_with("--arena406-seen") or x.begins_with("--arena406-census")):
		var p: Node = load("res://scripts/level/arena406/arena406_log.gd").new(); p.name = "Arena406Log"
		L.add_child(p)
