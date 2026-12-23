extends RefCounted
## l858 probe (dev only, scripts/level/l858/l858_log.gd): `--l858-walk=<seconds>`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--l858-walk="):
			var n: Node = load("res://scripts/level/l858/l858_log.gd").new(); n.name = "L858Log"; L.add_child(n); return
