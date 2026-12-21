extends RefCounted
## grind495: late file, tools only (the change itself is scripts/level/grind495/grind495.gd, called from player.gd):
## `--grind495-probe[=out]` adds the ride probe (grind495_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grind495-probe"):
			var n: Node = load("res://scripts/level/grind495/grind495_probe.gd").new(); n.name = "Grind495Probe"
			L.add_child(n)
			break
