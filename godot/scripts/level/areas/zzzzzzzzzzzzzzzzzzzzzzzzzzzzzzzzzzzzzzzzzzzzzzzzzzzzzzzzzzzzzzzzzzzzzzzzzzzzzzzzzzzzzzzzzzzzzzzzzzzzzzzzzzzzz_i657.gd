extends RefCounted
## i657: late file. Dust under Vesk's dashes and landings from what is really drawn there (scripts/level/i657/). `--no-i657` = off.
static func build(L) -> void:
	if load("res://scripts/level/i657/i657.gd").on():
		var n: Node = load("res://scripts/level/i657/i657.gd").new(); n.name = "I657"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--i657-probe":
			var t: Node = load("res://scripts/level/i657/i657_probe.gd").new(); t.name = "I657Probe"; L.add_child(t); break
		if a == "--i657-test" or a.begins_with("--i657-shots="):
			var t: Node = load("res://scripts/level/i657/i657_test.gd").new(); t.name = "I657Test"; L.add_child(t); break
		if a == "--i695-probe":
			var t: Node = load("res://scripts/level/i695/i695_probe.gd").new(); t.name = "I695Probe"; L.add_child(t); break
		if a == "--i831-probe":
			var t: Node = load("res://scripts/level/i831/i831_probe.gd").new(); t.name = "I831Probe"; L.add_child(t); break
		if a in ["--i879-bake", "--i879-check"]:
			var t: Node = load("res://scripts/level/i879/i879_bake.gd").new(); t.name = "I879Bake"; L.add_child(t); break
