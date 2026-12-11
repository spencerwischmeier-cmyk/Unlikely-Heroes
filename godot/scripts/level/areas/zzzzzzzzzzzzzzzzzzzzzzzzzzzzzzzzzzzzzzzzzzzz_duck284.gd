extends RefCounted
## duck284: late file. Hearing Dodger and Vesk in fights (level/duck284/). `--duck284-log` adds the line logger.

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--duck284-log"):
		var lg: Node = load("res://scripts/level/duck284/duck284_log.gd").new(); lg.name = "Duck284Log"; L.add_child(lg)
