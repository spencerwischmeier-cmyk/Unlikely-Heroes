extends RefCounted
## atmos496: late file. Environment and atmosphere round 9, the mid-distance city (scripts/level/atmos496/atmos496.gd).
## `--no-atmos496` = off (also `--no-atmos496-<part>`), `--atmos496-log` = census. Stills: atmos495's tool with
## `--atmos495-pair --atmos495-node=Atmos496`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos496") or not ResourceLoader.exists("res://scripts/level/atmos496/atmos496.gd"): return
	var n: Node = load("res://scripts/level/atmos496/atmos496.gd").new(); n.name = "Atmos496"; n.set("L", L); L.add_child(n)
