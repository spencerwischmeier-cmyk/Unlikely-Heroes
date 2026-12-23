extends RefCounted
## f884 logger (dev only, scripts/level/f884/f884_log.gd): `--f884-log=<file.tsv>`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f884-log="):
			var n: Node = load("res://scripts/level/f884/f884_log.gd").new(); n.name = "F884Log"; L.add_child(n); return
