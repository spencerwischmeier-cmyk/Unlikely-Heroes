## gate421: gates, barriers and story blockers open on cue and never trap anyone (scripts/level/gate421/). `--no-gate421`.
## Dev: `--gate421-log[=<file>]` (gate421_log.gd).
static func build(L) -> void:
	load("res://scripts/level/gate421/gate421.gd").build(L)
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--gate421-log")):
		var p: Node = load("res://scripts/level/gate421/gate421_log.gd").new(); p.name = "Gate421Log"
		L.add_child(p)
