extends RefCounted
## w651: late file. Cloud shadows drift over the far city and the cloud floor (scripts/level/w651/w651.gd has the list).
## `--no-w651` = off, `--w651-log` = what was changed. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=W651`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-w651") or not ResourceLoader.exists("res://scripts/level/w651/w651.gd"): return
	var n: Node = load("res://scripts/level/w651/w651.gd").new(); n.name = "W651"; n.set("L", L); L.add_child(n)
