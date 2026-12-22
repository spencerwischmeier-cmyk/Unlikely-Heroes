extends RefCounted
## crowd498: late file, debug only: `--crowd498-check` (scripts/level/crowd498/)
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crowd498-check"):
			var n: Node = load("res://scripts/level/crowd498/crowd498_check.gd").new(); n.name = "Crowd498Check"; L.add_child(n); return
