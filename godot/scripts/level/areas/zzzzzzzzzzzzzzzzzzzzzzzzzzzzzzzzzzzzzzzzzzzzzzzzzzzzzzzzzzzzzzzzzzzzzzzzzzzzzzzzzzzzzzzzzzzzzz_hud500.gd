extends RefCounted
## hud500: late file, debug only: `--hud500-check=<dir>` (scripts/level/hud500/)
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud500-check="):
			var n: Node = load("res://scripts/level/hud500/hud500_check.gd").new(); n.name = "Hud500Check"; L.add_child(n); return
