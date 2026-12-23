extends RefCounted
## o771 logger (dev only, scripts/level/o771/o771_log.gd): `--o771-log=<tsv>`, `--o771-drive`
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o771-log="):
			var n: Node = load("res://scripts/level/o771/o771_log.gd").new(); n.name = "O771Log"; L.add_child(n); return
