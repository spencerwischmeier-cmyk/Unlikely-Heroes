extends RefCounted
## arena496: fights read from the far side of the arena (scripts/level/arena496/). Late file.
## Dev: `--arena496-far=<dir>` (arena496_log.gd).
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--arena496-")):
		var p: Node = load("res://scripts/level/arena496/arena496_log.gd").new(); p.name = "Arena496Log"
		L.add_child(p)
