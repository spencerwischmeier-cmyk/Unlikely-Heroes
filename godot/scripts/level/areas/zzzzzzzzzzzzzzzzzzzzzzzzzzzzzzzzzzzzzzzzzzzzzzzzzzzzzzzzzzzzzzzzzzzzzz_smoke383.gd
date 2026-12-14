extends RefCounted
## smoke383: late file. Smoke, steam, mist and dust drift with wind225's shared wind and fade out under roofs:
## scripts/level/smoke383/smoke383.gd. `--no-smoke383` turns it off; `--smoke383-log` prints what it changed;
## `--smoke383-probe` logs every emitter and quits (smoke383_probe.gd); `--smoke383-shots=<prefix>` saves stills.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var S = load("res://scripts/level/smoke383/smoke383.gd")
	if S.on():
		var n: Node = S.new(); n.name = "Smoke383"; n.L = L; L.add_child(n)
	if "--smoke383-probe" in args:
		var P: Node = load("res://scripts/level/smoke383/smoke383_probe.gd").new(); P.name = "Smoke383Probe"; P.L = L; L.add_child(P)
	for a in args:
		if a.begins_with("--smoke383-shots="):
			var T: Node = load("res://scripts/level/smoke383/smoke383_shots.gd").new(); T.name = "Smoke383Shots"; T.L = L; L.add_child(T)
