extends RefCounted
## env477: late file. Environment and atmosphere round 7 (scripts/level/env477/env477.gd).
## `--no-env477` = off (also `--no-env477-<area>`), `--env477-log` = census.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-env477") or not ResourceLoader.exists("res://scripts/level/env477/env477.gd"): return
	var n: Node = load("res://scripts/level/env477/env477.gd").new(); n.name = "Env477"; n.set("L", L); L.add_child(n)
