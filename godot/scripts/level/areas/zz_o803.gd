extends RefCounted
## o803 logger (dev only, scripts/level/o803/o803_log.gd): `--o803-log=<file>`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o803-log="):
			var n: Node = load("res://scripts/level/o803/o803_log.gd").new(); n.name = "O803Log"; L.add_child(n); return
