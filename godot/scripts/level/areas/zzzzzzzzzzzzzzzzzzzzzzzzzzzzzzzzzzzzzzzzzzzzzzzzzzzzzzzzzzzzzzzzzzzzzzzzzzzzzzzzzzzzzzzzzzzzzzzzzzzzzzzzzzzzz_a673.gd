extends RefCounted
## a673: only the dev test (`--a673-test`) is built here; the hook is in audio_director.gd (scripts/level/a673/a673.gd).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--a673-test"): return
	var n := Node.new(); n.set_script(load("res://scripts/level/a673/a673_test.gd")); n.name = "A673Test"; L.add_child(n)
