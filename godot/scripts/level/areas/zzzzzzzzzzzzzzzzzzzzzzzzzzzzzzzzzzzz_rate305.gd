extends RefCounted
## rate305: late file. Dodger's ratings and the combo count are fair (scripts/level/rate305/, `--no-rate305`);
## `--rate305-log[=tag]` adds the rating / combo logger.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rate305-log"):
			var n: Node = load("res://scripts/level/rate305/rate305_log.gd").new(); n.name = "Rate305Log"
			L.add_child(n)
			break
