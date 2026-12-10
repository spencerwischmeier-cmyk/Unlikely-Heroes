extends RefCounted
## vis181: visual pass 1 fixes (see scripts/level/vis181/vis181.gd). `--no-vis181` = off.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-vis181"): return
	var n: Node = load("res://scripts/level/vis181/vis181.gd").new(); n.name = "Vis181"; L.add_child(n)
