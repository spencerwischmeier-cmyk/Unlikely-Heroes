extends RefCounted
## vis268: visual pass 3 items O, P, Q (see scripts/level/vis268/vis268.gd). `--no-vis268` = off (M and N are in panic/evac.gd and
## react/react44_props.gd, same flag).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-vis268"): return
	var n: Node = load("res://scripts/level/vis268/vis268.gd").new(); n.name = "Vis268"; n.L = L; L.add_child(n)
