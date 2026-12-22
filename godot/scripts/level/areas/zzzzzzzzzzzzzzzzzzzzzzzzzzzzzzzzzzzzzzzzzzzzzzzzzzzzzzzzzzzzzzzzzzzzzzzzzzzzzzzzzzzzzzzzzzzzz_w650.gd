extends RefCounted
## w650: late file. Trams, cars and traffic lights on the far floating districts (scripts/level/w650/w650.gd has the list).
## `--no-w650` = off, `--w650-log` = census. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=W650Life`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-w650") or not ResourceLoader.exists("res://scripts/level/w650/w650.gd"): return
	var n: Node = load("res://scripts/level/w650/w650.gd").new(); n.name = "W650Life"; n.set("L", L); L.add_child(n)
