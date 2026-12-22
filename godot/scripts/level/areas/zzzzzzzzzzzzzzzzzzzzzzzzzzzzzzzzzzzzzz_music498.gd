extends RefCounted
## music498: late file. The fight music's level against the effects (scripts/level/music498/). `--no-music498` = off.
static func build(L) -> void:
	var M := preload("res://scripts/level/music498/music498.gd")
	if M.usable(): var n: Node = M.new(); n.name = "Music498"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--music498-log="): L.add_child(load("res://scripts/level/music498/music498_log.gd").new())
	if OS.get_cmdline_user_args().has("--music498-bench"): L.add_child(load("res://scripts/level/music498/music498_bench.gd").new())
