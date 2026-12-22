extends RefCounted
## jobs496: late file. Side jobs in free roam (scripts/level/jobs496/). `--no-jobs496` = off; `--jobs496-probe[=out]` = the probe.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--jobs496-probe")):
		var g: Node = load("res://scripts/level/jobs496/jobs496_probe.gd").new(); g.name = "Jobs496Probe"; L.add_child(g)
	if a.has("--no-jobs496") or not ResourceLoader.exists("res://scripts/level/jobs496/jobs496.gd"): return
	var n: Node = load("res://scripts/level/jobs496/jobs496.gd").new(); n.name = "Jobs496"; L.add_child(n)
