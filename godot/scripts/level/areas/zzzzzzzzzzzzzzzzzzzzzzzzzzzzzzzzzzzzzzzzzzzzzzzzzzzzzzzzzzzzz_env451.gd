extends RefCounted
## env451: late file. Environment and atmosphere round 6 (scripts/level/env451/env451.gd).
## `--no-env451` = off (also `--no-env451-<plaza|routes|gate|row|mast|turbines>`, `--no-env451-air`), `--env451-log` = census.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-env451") or not ResourceLoader.exists("res://scripts/level/env451/env451.gd"): return
	var n: Node = load("res://scripts/level/env451/env451.gd").new(); n.name = "Env451"; n.set("L", L); L.add_child(n)
