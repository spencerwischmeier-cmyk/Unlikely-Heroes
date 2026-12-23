extends RefCounted
## f793: late file. Work Crew bots find a way round (level/f793/). `--f793-test` adds the fixed start-to-goal test.

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--f793-test"):
		var n: Node = load("res://scripts/level/f793/f793_test.gd").new(); n.name = "F793Test"; n.zone = L.islands.yard_row; L.get_tree().root.add_child.call_deferred(n)
