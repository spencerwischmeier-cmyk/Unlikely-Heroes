extends RefCounted
## grind315: late file. Rail grinding feel (scripts/level/grind315/grind315.gd, `--no-grind315`);
## `--grind315-probe[=out]` adds the rail probe (grind315_probe.gd).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-grind315"):
		var g: Node = load("res://scripts/level/grind315/grind315.gd").new(); g.name = "Grind315"
		L.add_child(g)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grind315-probe"):
			var n: Node = load("res://scripts/level/grind315/grind315_probe.gd").new(); n.name = "Grind315Probe"
			L.add_child(n)
			break
