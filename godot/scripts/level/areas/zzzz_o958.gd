extends RefCounted
## o958: what side jobs and City Runs cost a frame (`--o958-probe=<ids>`), and that the card looks the same (`--o958-same=<prefix>`).
static func build(L) -> void:
	if " ".join(OS.get_cmdline_user_args()).contains("--o958-probe"):
		var t := Node.new(); t.set_script(load("res://scripts/level/o958/o958_probe.gd")); L.get_tree().root.add_child.call_deferred(t)
	if " ".join(OS.get_cmdline_user_args()).contains("--o958-same"):
		var t := Node.new(); t.set_script(load("res://scripts/level/o958/o958_same.gd")); L.get_tree().root.add_child.call_deferred(t)
