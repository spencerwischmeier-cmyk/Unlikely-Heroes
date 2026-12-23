extends RefCounted
## f855 logger (dev only, scripts/level/f855/f855_log.gd): `--f855-log=<file>`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f855-log="):
			var n: Node = load("res://scripts/level/f855/f855_log.gd").new(); n.name = "F855Log"; L.add_child(n); return
