extends RefCounted
## visual495: late file, dev only. `--visual495-shots=<dir>` starts the route still tool (scripts/level/visual495/visual495_shots.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--visual495-shots="):
			var t: Node = load("res://scripts/level/visual495/visual495_shots.gd").new(); t.name = "Visual495Shots"; L.add_child(t)
		elif a.begins_with("--visual495-what="):
			var w: Node = load("res://scripts/level/visual495/visual495_what.gd").new(); w.name = "Visual495What"; L.add_child(w)
		elif a == "--visual495-hung":
			var h: Node = load("res://scripts/level/visual495/visual495_hung.gd").new(); h.name = "Visual495Hung"; L.add_child(h)
		elif a == "--visual495-spikes":
			var s: Node = load("res://scripts/level/visual495/visual495_spikes.gd").new(); s.name = "Visual495Spikes"; L.add_child(s)
