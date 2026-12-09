extends RefCounted
## dock180: late file. Spencer's 9 Dec fixes for the off-world boarding area, the Skyline Cableway, Depot 7 and
## Bay 3 (scripts/level/dock180/dock180.gd). `--no-dock180` leaves the fixes out (the still tool stays).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--dock180-shots=") or a.begins_with("--dock180-dump="):
			var sh: Node = load("res://scripts/level/dock180/dock180_shots.gd").new(); L.add_child(sh)
	if args.has("--no-dock180"): return
	var D: Node = load("res://scripts/level/dock180/dock180.gd").new(); D.name = "Dock180"; D.L = L; L.add_child(D)
