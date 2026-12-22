extends RefCounted
## air496: late file. Weather and air in each area (scripts/level/air496/air496.gd). `--no-air496` = off.
## Dev: `--air496-test`, `--air496-shots=<prefix>`, `--air496-cost`, `--air496-log`.
static func build(L) -> void:
	var A = load("res://scripts/level/air496/air496.gd")
	if A.on():
		var n: Node3D = A.new(); n.name = "Air496"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--air496-test" or a == "--air496-cost" or a == "--air496-rate" or a == "--air496-gulls" or a.begins_with("--air496-shots="):
			var t: Node = load("res://scripts/level/air496/air496_test.gd").new(); t.name = "Air496Test"; t.L = L; L.add_child(t); break
