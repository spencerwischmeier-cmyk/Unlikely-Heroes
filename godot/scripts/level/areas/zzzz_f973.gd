extends RefCounted
## f973: the test that starts 20 waits and pauses (`--f973-test`); the fixes sit in the scripts themselves (scripts/level/f973/f973.gd).
static func build(L) -> void:
	if " ".join(OS.get_cmdline_user_args()).contains("--f973-test"):
		var t := Node.new(); t.set_script(load("res://scripts/level/f973/f973_test.gd")); L.get_tree().root.add_child.call_deferred(t)
