extends RefCounted
## atmos497: late file. Environment and atmosphere round 10, the city answers the Crane Bot's defeat
## (scripts/level/atmos497/atmos497.gd has the list). `--no-atmos497` = off (also `--no-atmos497-<part>`),
## `--atmos497-log` = census. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=Atmos497`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos497") or not ResourceLoader.exists("res://scripts/level/atmos497/atmos497.gd"): return
	var n: Node = load("res://scripts/level/atmos497/atmos497.gd").new(); n.name = "Atmos497"; n.set("L", L); L.add_child(n)
