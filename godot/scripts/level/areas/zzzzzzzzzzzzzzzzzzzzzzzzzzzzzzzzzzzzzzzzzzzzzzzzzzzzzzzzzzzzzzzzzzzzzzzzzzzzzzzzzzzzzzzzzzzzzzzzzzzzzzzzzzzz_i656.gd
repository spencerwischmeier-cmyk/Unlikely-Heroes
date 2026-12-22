extends RefCounted
## i656: late file. Lamps, sacks and wires answer shots and the wrench (scripts/level/i656/i656.gd). `--no-i656` = off.
## Dev: `--i656-test`, `--i656-cost`, `--i656-shots=<prefix>`, `--i656-log`.
static func build(L) -> void:
	if load("res://scripts/level/i656/i656_rec.gd").on():
		var n: Node = load("res://scripts/level/i656/i656.gd").new(); n.name = "I656"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--i656-test" or a == "--i656-cost" or a.begins_with("--i656-shots="):
			var t: Node = load("res://scripts/level/i656/i656_test.gd").new(); t.name = "I656Test"; L.add_child(t); break
