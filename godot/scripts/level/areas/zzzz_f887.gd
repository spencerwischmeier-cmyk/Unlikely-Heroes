extends RefCounted
## f887 (a slow PC): the logger `--f887-walk`. The rules are in scripts/level/f887/f887.gd.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--f887-walk"): return
	var n := Node.new(); n.set_script(load("res://scripts/level/f887/f887_log.gd")); n.name = "F887Log"; L.get_tree().root.add_child.call_deferred(n)
