extends RefCounted
## atmos501: late file. Environment and atmosphere round 13, the far districts' lights go out in the panic and come back
## with atmos497's recovery (scripts/level/atmos501/atmos501.gd has the list). `--no-atmos501` = off, `--atmos501-log` =
## census. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=Atmos501 --atmos501-k=0`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos501") or not ResourceLoader.exists("res://scripts/level/atmos501/atmos501.gd"): return
	var n: Node = load("res://scripts/level/atmos501/atmos501.gd").new(); n.name = "Atmos501"; n.set("L", L); L.add_child(n)
