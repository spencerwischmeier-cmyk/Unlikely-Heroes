extends RefCounted
## find442: finding a secret feels like a discovery (level/find442/find442.gd; `--no-find442` = off,
## `--find442-log` with `--repeat271-log=<tsv>` logs first sightings either way).

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--find442-shots=") or a == "--find442-probe":
			var g := Node.new(); g.set_script(load("res://scripts/level/find442/find442_shots.gd")); g.name = "Find442Shots"
			L.add_child(g)
	if args.has("--no-find442") and not args.has("--find442-log"): return
	var f := Node.new(); f.set_script(load("res://scripts/level/find442/find442.gd")); f.name = "Find442"
	L.add_child(f)
