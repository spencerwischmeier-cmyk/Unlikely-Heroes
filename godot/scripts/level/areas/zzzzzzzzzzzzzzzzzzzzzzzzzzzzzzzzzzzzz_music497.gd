extends RefCounted
## music497: late file. The music around City Runs and side jobs (scripts/level/music497/). `--no-music497` = off.
static func build(L) -> void:
	var M := preload("res://scripts/level/music497/music497.gd")
	if M.usable(): var n: Node = M.new(); n.name = "Music497"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--music497-test"): L.add_child(load("res://scripts/level/music497/music497_test.gd").new())
