extends RefCounted
## puff507: late file, debug only: `--puff507-check=<dir>` (scripts/level/puff507/)
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--puff507-check="):
			var n: Node = load("res://scripts/level/puff507/puff507_check.gd").new(); n.name = "Puff507Check"; L.add_child(n); return
