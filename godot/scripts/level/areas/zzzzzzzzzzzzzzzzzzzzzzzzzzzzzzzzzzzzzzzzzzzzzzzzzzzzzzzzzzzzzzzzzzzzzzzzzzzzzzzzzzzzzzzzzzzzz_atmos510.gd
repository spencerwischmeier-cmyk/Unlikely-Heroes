extends RefCounted
## atmos510: late file. Environment and atmosphere round 15, emergency searchlights on the far tower ring during the
## panic (scripts/level/atmos510/atmos510.gd has the list). `--no-atmos510` = off, `--atmos510-log` = census.
## Stills: atmos495's tool with `--atmos495-pair --atmos495-node=Atmos510 --atmos501-k=0`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-atmos510") or not ResourceLoader.exists("res://scripts/level/atmos510/atmos510.gd"): return
	var n: Node = load("res://scripts/level/atmos510/atmos510.gd").new(); n.name = "Atmos510"; n.set("L", L); L.add_child(n)
