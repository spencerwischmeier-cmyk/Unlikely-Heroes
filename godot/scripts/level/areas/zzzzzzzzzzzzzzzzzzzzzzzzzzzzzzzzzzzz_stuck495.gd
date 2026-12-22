extends RefCounted
## stuck495: places Vesk got stuck or caught (scripts/level/stuck495/). `--no-stuck495` leaves the fixes out.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--stuck495-quiet":
			var q: Node = load("res://scripts/level/stuck495/stuck495_quiet.gd").new(); q.name = "Stuck495Quiet"; L.add_child(q)
		elif a.begins_with("--stuck495-sweep") or a.begins_with("--stuck495-runs") or a.begins_with("--stuck495-still") or a == "--stuck495-holders" or a.begins_with("--stuck495-near") or a.begins_with("--stuck495-blank"):
			var p: Node = load("res://scripts/level/stuck495/stuck495_probe.gd").new(); p.name = "Stuck495Probe"; L.add_child(p)
		elif a.begins_with("--stuck496-tour="):
			var w: Node = load("res://scripts/level/stuck496/stuck496_tour.gd").new(); w.name = "Stuck496Tour"; L.add_child(w)
