extends RefCounted
## atmos508: late file. Environment and atmosphere round 14, the far tower ring's windows go out with atmos501's districts
## in the panic and come back with them (scripts/level/atmos508/atmos508.gd has the list). `--no-atmos508` = off,
## `--atmos508-log` = census. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=Atmos508 --atmos501-k=0`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos508") or not ResourceLoader.exists("res://scripts/level/atmos508/atmos508.gd"): return
	var n: Node = load("res://scripts/level/atmos508/atmos508.gd").new(); n.name = "Atmos508"; n.set("L", L); L.add_child(n)
