extends RefCounted
## plaza178: late file (scripts/level/plaza178/plaza178.gd). Dock plaza and market fixes from Spencer's 9 Dec playtest; `--no-plaza178`
## leaves them out. `--plaza178-shots=<prefix>` is a dev still tool (plaza178/shots.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--plaza178-shots="):
			var sh: Node = load("res://scripts/level/plaza178/shots.gd").new(); L.add_child(sh)
		if a.begins_with("--plaza178-audit=") or a.begins_with("--plaza178-flats="):
			var au: Node = load("res://scripts/level/plaza178/audit.gd").new(); L.add_child(au)
	if args.has("--no-plaza178"): return
	var C: Node = load("res://scripts/level/plaza178/plaza178.gd").new(); C.name = "Plaza178"; L.add_child(C)
