extends RefCounted
## jobs495: late file. Side jobs feel and variety (scripts/level/jobs495/). `--no-jobs495` = off; `--jobs495-probe=<modes>` = the player probe.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--jobs495-probe")):
		var g: Node = load("res://scripts/level/jobs495/jobs495_probe.gd").new(); g.name = "Jobs495Probe"; L.add_child(g)
	if a.has("--no-jobs495") or not ResourceLoader.exists("res://scripts/level/jobs495/jobs495.gd"): return
	var n: Node = load("res://scripts/level/jobs495/jobs495.gd").new(); n.name = "Jobs495"; L.add_child(n)
