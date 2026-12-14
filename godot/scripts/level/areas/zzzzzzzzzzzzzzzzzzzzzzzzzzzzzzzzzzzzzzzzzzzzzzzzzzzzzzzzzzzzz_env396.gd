extends RefCounted
## env396: late file. Eye-level environment and atmosphere round 3 (scripts/level/env396/env396.gd).
## `--no-env396` = off (also `--no-env396-<plaza|docks>`, `--no-env396-air`), `--env396-log` = census.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-env396") or not ResourceLoader.exists("res://scripts/level/env396/env396.gd"): return
	var n: Node = load("res://scripts/level/env396/env396.gd").new(); n.name = "Env396"; n.set("L", L); L.add_child(n)
