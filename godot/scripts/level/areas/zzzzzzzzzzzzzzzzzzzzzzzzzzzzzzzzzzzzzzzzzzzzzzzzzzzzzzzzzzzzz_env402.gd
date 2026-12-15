extends RefCounted
## env402: late file. Environment and atmosphere round 4 (scripts/level/env402/env402.gd).
## `--no-env402` = off (also `--no-env402-<junk|yard|sky>`, `--no-env402-air`), `--env402-log` = census.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-env402") or not ResourceLoader.exists("res://scripts/level/env402/env402.gd"): return
	var n: Node = load("res://scripts/level/env402/env402.gd").new(); n.name = "Env402"; n.set("L", L); L.add_child(n)
