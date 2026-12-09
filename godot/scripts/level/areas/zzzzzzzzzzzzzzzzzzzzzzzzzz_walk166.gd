extends RefCounted
## walk166: late file. `--no-walk166` = off. Always-up guard over the Wash Nook's open north lip (scripts/level/walk166/walk166.gd). Dev: `--walk166-test`.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-walk166"):
		var d: Node = load("res://scripts/level/walk166/walk166.gd").new(); d.name = "Walk166"; L.add_child(d)
	if args.has("--walk166-test"):
		var t: Node = load("res://scripts/level/walk166/walk166_test.gd").new(); t.name = "Walk166Test"; L.add_child(t)
	for a in args:
		if a.begins_with("--walk166-shots="):
			var sh: Node = load("res://scripts/level/walk166/walk166_shots.gd").new(); L.add_child(sh)
