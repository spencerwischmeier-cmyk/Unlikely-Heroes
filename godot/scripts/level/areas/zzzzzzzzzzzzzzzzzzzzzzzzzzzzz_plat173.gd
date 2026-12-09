extends RefCounted
## plat173: late file. New top surfaces for the floating and moving platforms (scripts/level/plat173/plat173.gd).
## `--no-plat173` leaves it out.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--plat173-shots="):
			var sh: Node = load("res://scripts/level/plat173/plat173_shots.gd").new(); sh.L = L; L.add_child(sh)
	if args.has("--no-plat173"): return
	var P: Node = load("res://scripts/level/plat173/plat173.gd").new(); P.name = "Plat173"; P.L = L; L.add_child(P)
