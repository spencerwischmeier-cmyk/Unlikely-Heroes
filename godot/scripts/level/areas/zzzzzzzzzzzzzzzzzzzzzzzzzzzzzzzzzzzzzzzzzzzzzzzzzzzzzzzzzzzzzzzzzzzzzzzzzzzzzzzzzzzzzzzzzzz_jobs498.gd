extends RefCounted
## jobs498: late file. Side jobs and City Runs apart (scripts/level/jobs498/). `--no-jobs498` = off; `--jobs498-probe` = the probe.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.has("--jobs498-probe"):
		var g: Node = load("res://scripts/level/jobs498/jobs498_probe.gd").new(); g.name = "Jobs498Probe"; L.add_child(g)
	if a.has("--no-jobs498") or not ResourceLoader.exists("res://scripts/level/jobs498/jobs498.gd"): return
	var n: Node = load("res://scripts/level/jobs498/jobs498.gd").new(); n.name = "Jobs498"; L.add_child(n)
