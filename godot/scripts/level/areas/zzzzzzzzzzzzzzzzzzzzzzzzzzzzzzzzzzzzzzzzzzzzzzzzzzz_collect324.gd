extends RefCounted
## collect324: late file. Pickups are collected cleanly (scripts/level/collect324/collect324.gd); `--no-collect324` leaves it out.
## `--collect324-log` runs the bot log (collect324_log.gd) instead of play.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var log_on := false
	for a in args: if a.begins_with("--collect324-log") or a.begins_with("--collect324-shots="): log_on = true
	if not args.has("--no-collect324"):
		var n: Node = load("res://scripts/level/collect324/collect324.gd").new(); n.name = "Collect324"
		L.add_child(n)
	if log_on:
		var t: Node = load("res://scripts/level/collect324/collect324_log.gd").new(); t.name = "Collect324Log"
		L.add_child(t)
