extends RefCounted
## finds498 dev tool only (scripts/level/finds498/finds498_probe.gd): finished saves and phone cost for the washers' spots and pickups.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds498-"):
			var p: Node = load("res://scripts/level/finds498/finds498_probe.gd").new(); p.name = "Finds498"; L.add_child(p); return
