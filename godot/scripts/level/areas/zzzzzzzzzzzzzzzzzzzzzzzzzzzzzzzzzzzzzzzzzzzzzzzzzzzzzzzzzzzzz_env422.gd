extends RefCounted
## env422: late file. Environment and atmosphere round 5 (scripts/level/env422/env422.gd).
## `--no-env422` = off (also `--no-env422-<gardens|market|docks>`, `--no-env422-air`), `--env422-log` = census.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-env422") or not ResourceLoader.exists("res://scripts/level/env422/env422.gd"): return
	var n: Node = load("res://scripts/level/env422/env422.gd").new(); n.name = "Env422"; n.set("L", L); L.add_child(n)
