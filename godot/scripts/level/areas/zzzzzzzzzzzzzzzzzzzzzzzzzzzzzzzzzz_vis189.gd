extends RefCounted
## vis189: visual pass 2 fixes D, F, H, I, J (see scripts/level/vis189/vis189.gd). `--no-vis189` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-vis189"): return
	var n: Node = load("res://scripts/level/vis189/vis189.gd").new(); n.name = "Vis189"; n.L = L; L.add_child(n)
