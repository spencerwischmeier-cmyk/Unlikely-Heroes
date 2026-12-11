extends RefCounted
## vo282: late file. Voice lines at an even level (level/vo282/). `--vo282-log` adds the line logger.

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--vo282-log") or OS.get_cmdline_user_args().has("--vo282-dump"):
		var lg: Node = load("res://scripts/level/vo282/vo282_log.gd").new(); lg.name = "Vo282Log"; L.add_child(lg)
