extends RefCounted
## f939: the clock that stands still under a pause (scripts/level/f939/f939.gd), and its test `--f939-test`.
static func build(L) -> void:
	preload("res://scripts/level/f939/f939.gd").start(L.get_tree())
	if " ".join(OS.get_cmdline_user_args()).contains("--f939-test"):
		var n := Node.new(); n.set_script(load("res://scripts/level/f939/f939_test.gd")); L.get_tree().root.add_child.call_deferred(n)
