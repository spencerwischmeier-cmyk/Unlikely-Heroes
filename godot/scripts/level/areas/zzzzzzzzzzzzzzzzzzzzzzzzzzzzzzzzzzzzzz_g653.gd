extends RefCounted
## g653: late file. `--g653-dump=<dir>` saves the level's meshes for the shadow check (g653_dump.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--g653-nodraw"): L.get_viewport().disable_3d = true      # for probes that only read the level
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g653-sun="):
			var q: Node = load("res://scripts/level/g653/g653_sun.gd").new(); q.name = "G653Sun"; L.add_child(q)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g653-dump="):
			var p: Node = load("res://scripts/level/g653/g653_dump.gd").new(); p.name = "G653Dump"; L.add_child(p)
