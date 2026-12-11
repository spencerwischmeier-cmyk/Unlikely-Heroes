extends RefCounted
## pickup261: late file. Drops land reachable, glint when lying and are logged (scripts/level/pickup261/pickup261.gd).
## `--no-pickup261` leaves the fixes out (the log still runs with `--pickup261-log`).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var shots := false
	for a in args: if a.begins_with("--pickup261-shots="): shots = true
	if args.has("--pickup261-test") or shots:
		var t: Node = load("res://scripts/level/pickup261/pickup261_test.gd").new(); t.name = "Pickup261Test"
		L.add_child(t)
	if args.has("--no-pickup261") and not args.has("--pickup261-log"): return
	var n: Node = load("res://scripts/level/pickup261/pickup261.gd").new(); n.name = "Pickup261"
	L.add_child(n)
