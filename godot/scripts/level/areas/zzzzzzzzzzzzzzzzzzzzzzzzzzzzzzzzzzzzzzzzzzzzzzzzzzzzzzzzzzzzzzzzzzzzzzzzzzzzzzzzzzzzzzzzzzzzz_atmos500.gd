extends RefCounted
## atmos500: late file. Environment and atmosphere round 12, far ships on the exodus line before the boss, and atmos499's
## contrails easing out along atmos497's recovery (scripts/level/atmos500/atmos500.gd has the list). `--no-atmos500` = off,
## `--atmos500-log` = census. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=Atmos500`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos500") or not ResourceLoader.exists("res://scripts/level/atmos500/atmos500.gd"): return
	var n: Node = load("res://scripts/level/atmos500/atmos500.gd").new(); n.name = "Atmos500"; n.set("L", L); L.add_child(n)
