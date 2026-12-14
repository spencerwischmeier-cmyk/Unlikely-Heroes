extends RefCounted
## bark388: late file. Every bark fits the moment it's said in (level/bark388/bark388.gd; `--no-bark388` off).
## `--bark388-log=<file>` adds the logger (bark388_log.gd).
static func build(L) -> void:
	if " ".join(OS.get_cmdline_user_args()).contains("--bark388-log"):
		var lg := Node.new(); lg.name = "Bark388Log"; lg.set_script(load("res://scripts/level/bark388/bark388_log.gd")); L.add_child.call_deferred(lg)
