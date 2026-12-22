extends RefCounted
## w691: late file. Washing lines, vents and flags on the far districts, in the shared wind (scripts/level/w691/w691.gd has the list).
## `--no-w691` = off, `--w691-log` = census. Stills: atmos495's tool with `--atmos495-pair --atmos495-node=W691Roofs`.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-w691"): return
	var n: Node = preload("res://scripts/level/w691/w691.gd").new(); n.name = "W691Roofs"; n.set("L", L); L.add_child(n)
