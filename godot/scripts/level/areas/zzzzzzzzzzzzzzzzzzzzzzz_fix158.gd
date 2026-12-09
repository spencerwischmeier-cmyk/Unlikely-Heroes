extends RefCounted
## fix158: late file. `--no-fix158` = off. Test only so far: `--fix158-swing-test` tries EVERY hook from the real ledges around it
## (scripts/level/fix158/swing_cover.gd). The bays clean-up fix lives in scripts/level/clutter151/ (`--clutter151-test`).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-fix158"): return
	if args.has("--fix158-swing-test"):
		var t: Node = load("res://scripts/level/fix158/swing_cover.gd").new(); t.name = "Fix158Swing"
		L.add_child(t)
	for a in args:
		if a.begins_with("--fix158-shots="):
			var sh: Node = load("res://scripts/level/fix158/shots.gd").new(); sh.name = "Fix158Shots"; sh.prefix = a.substr(15)
			L.add_child(sh)
