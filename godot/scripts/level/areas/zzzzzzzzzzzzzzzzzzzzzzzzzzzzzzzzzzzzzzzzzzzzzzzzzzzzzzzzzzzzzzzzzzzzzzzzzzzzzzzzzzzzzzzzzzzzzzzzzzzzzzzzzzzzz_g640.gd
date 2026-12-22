extends RefCounted
## g640: late file, test only: `--g640-probe` (scripts/level/g640/g640_probe.gd). The fixes themselves hook in where each effect is built.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--g640-probe"): L.add_child(load("res://scripts/level/g640/g640_probe.gd").new())
	if OS.get_cmdline_user_args().has("--g650-probe"): var p: Node = load("res://scripts/level/g650/g650_probe.gd").new(); p.L = L; L.add_child(p)
