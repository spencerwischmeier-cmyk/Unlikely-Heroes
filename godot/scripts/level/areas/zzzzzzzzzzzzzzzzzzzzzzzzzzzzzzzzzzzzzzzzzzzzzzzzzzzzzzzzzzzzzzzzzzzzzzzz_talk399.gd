extends RefCounted
## talk399: late file. People talking together look like they're talking (level/talk399/talk399.gd; `--no-talk399` off).
## `--talk399-log=<file>` adds the chat-group logger (talk399_log.gd), `--talk399-shots=<dir>` the stills.
static func build(L) -> void:
	if preload("res://scripts/level/talk399/talk399.gd").ON:
		var t := Node.new(); t.name = "Talk399"; t.set_script(load("res://scripts/level/talk399/talk399.gd")); L.add_child.call_deferred(t)
	if " ".join(OS.get_cmdline_user_args()).contains("--talk399-log"):
		var lg := Node.new(); lg.name = "Talk399Log"; lg.set_script(load("res://scripts/level/talk399/talk399_log.gd")); L.add_child.call_deferred(lg)
	if " ".join(OS.get_cmdline_user_args()).contains("--talk399-shots"):
		var sh := Node.new(); sh.name = "Talk399Shots"; sh.set_script(load("res://scripts/level/talk399/talk399_shots.gd")); L.add_child.call_deferred(sh)
