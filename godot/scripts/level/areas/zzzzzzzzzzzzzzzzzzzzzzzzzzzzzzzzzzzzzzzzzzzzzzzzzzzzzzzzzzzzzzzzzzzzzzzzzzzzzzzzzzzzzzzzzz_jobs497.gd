extends RefCounted
## jobs497: late file. Side-job card and clock, fair endings (scripts/level/jobs497/). `--no-jobs497` = off; `--jobs497-probe=<modes>` = the probe.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--jobs497-probe")):
		var g: Node = load("res://scripts/level/jobs497/jobs497_probe.gd").new(); g.name = "Jobs497Probe"; L.add_child(g)
	if a.has("--no-jobs497") or not ResourceLoader.exists("res://scripts/level/jobs497/jobs497.gd"): return
	var n: Node = load("res://scripts/level/jobs497/jobs497.gd").new(); n.name = "Jobs497"; L.add_child(n)
