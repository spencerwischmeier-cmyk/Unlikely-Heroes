extends RefCounted
## l765 loggers (dev only, scripts/level/l765/l765_log.gd): `--l765-log=<file>`, `--l765-look=<dir>`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--l765-log=") or a.begins_with("--l765-look="):
			var n: Node = load("res://scripts/level/l765/l765_log.gd").new(); n.name = "L765Log"; L.add_child(n); return
