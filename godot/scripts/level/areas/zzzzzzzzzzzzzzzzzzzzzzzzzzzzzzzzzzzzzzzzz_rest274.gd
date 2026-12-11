extends RefCounted
## rest274: late file. Things that should sit still (level/rest274/). `--rest274-probe[=<secs>] [--rest274-fights]
## [--rest274-each]` adds the probe, `--rest274-drift[=<min>]` the whole-session drift check, `--rest274-knock` the
## return-pop check; the fix (rest274.gd) is on unless `--no-rest274`.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--rest274-probe" or a.begins_with("--rest274-probe="):
			var p: Node = load("res://scripts/level/rest274/rest274_probe.gd").new(); p.name = "Rest274Probe"; L.add_child(p)
		if a == "--rest274-drift" or a.begins_with("--rest274-drift="):
			var d: Node = load("res://scripts/level/rest274/rest274_drift.gd").new(); d.name = "Rest274Drift"; L.add_child(d)
		if a == "--rest274-knock":
			var k: Node = load("res://scripts/level/rest274/rest274_knock.gd").new(); k.name = "Rest274Knock"; L.add_child(k)
	if load("res://scripts/level/rest274/rest274.gd").ON:
		var r: Node = load("res://scripts/level/rest274/rest274.gd").new(); r.name = "Rest274"; L.add_child(r)
