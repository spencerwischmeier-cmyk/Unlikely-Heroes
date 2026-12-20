extends RefCounted
## crowd488: late file. Citizens standing inside props: the panic crowd's grid against colliders, the life passes'
## still citizens and the reactive props at their feet (level/crowd488/; `--no-crowd488` off, `--crowd488-log` prints).

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-crowd488"): return
	var n: Node = load("res://scripts/level/crowd488/crowd488.gd").new(); n.name = "Crowd488"; L.add_child(n)
