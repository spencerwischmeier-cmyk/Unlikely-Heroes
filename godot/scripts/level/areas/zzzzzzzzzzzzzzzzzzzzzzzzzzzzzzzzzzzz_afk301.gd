extends RefCounted
## afk301: late file. When the player puts the controller down (scripts/level/afk301/, `--no-afk301`);
## `--afk301-log[=tag]` adds the idle logger.
static func build(L) -> void:
	if preload("res://scripts/level/afk301/afk301.gd").ON:
		var w: Node = load("res://scripts/level/afk301/afk301.gd").new(); w.name = "Afk301"
		L.add_child(w)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--afk301-log"):
			var n: Node = load("res://scripts/level/afk301/afk301_log.gd").new(); n.name = "Afk301Log"
			L.add_child(n)
			break
