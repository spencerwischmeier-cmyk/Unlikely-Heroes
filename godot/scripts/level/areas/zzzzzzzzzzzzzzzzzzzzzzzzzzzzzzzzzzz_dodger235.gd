extends RefCounted
## dodger235: Dodger in fights (scripts/level/dodger235/). Late file. `--no-dodger235` leaves it out;
## `--dodger235-probe` measures him in a fight (dodger235_probe.gd, dev); `--dodger235-shots=<prefix>` saves a 6-frame still strip (dev).
const D := preload("res://scripts/level/dodger235/dodger235.gd")
static func build(L) -> void:
	if D.on():
		var n: Node = D.new(); n.name = "Dodger235"
		L.add_child(n)
	if OS.get_cmdline_user_args().has("--dodger235-probe"):
		var p: Node = load("res://scripts/level/dodger235/dodger235_probe.gd").new(); p.name = "Dodger235Probe"
		L.add_child(p)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger235-shots="):
			var s: Node = load("res://scripts/level/dodger235/dodger235_shots.gd").new(); s.name = "Dodger235Shots"
			L.add_child(s)
