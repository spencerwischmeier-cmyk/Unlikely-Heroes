extends RefCounted
## air499: late file (after air496, whose checks it uses). Birds over the Roof Gardens, Signal Mast and Crane Yard, livelier far
## flocks (scripts/level/air499/air499.gd). `--no-air499` = off. Dev: `--air499-test`, `--air499-cost`, `--air499-shots=<prefix>`.
static func build(L) -> void:
	var A = load("res://scripts/level/air499/air499.gd")
	if A.on():
		var n: Node3D = A.new(); n.name = "Air499"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--air499-test" or a == "--air499-cost" or a.begins_with("--air499-shots="):
			var t: Node = load("res://scripts/level/air499/air499_test.gd").new(); t.name = "Air499Test"; t.L = L; L.add_child(t); break
