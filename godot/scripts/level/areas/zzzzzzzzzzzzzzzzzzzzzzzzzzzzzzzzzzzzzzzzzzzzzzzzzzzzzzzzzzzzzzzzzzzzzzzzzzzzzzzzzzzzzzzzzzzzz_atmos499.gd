extends RefCounted
## atmos499: late file. Environment and atmosphere round 11, contrails over the evacuating city before the boss
## (scripts/level/atmos499/atmos499.gd has the list). `--no-atmos499` = off, `--atmos499-log` = census.
## Stills: atmos495's tool with `--atmos495-pair --atmos495-node=Atmos499`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos499") or not ResourceLoader.exists("res://scripts/level/atmos499/atmos499.gd"): return
	var n: Node = load("res://scripts/level/atmos499/atmos499.gd").new(); n.name = "Atmos499"; n.set("L", L); L.add_child(n)
