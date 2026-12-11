extends RefCounted
## jobs251: late file. Side jobs feel pass (scripts/level/jobs251/). `--no-jobs251` = off; `--jobs251-probe[=out]` = the job-by-job probe.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--jobs251-probe")):
		var g: Node = load("res://scripts/level/jobs251/jobs251_probe.gd").new(); g.name = "Jobs251Probe"; L.add_child(g)
	if a.has("--no-jobs251") or not ResourceLoader.exists("res://scripts/level/jobs251/jobs251.gd"): return
	var n: Node = load("res://scripts/level/jobs251/jobs251.gd").new(); n.name = "Jobs251"; L.add_child(n)
