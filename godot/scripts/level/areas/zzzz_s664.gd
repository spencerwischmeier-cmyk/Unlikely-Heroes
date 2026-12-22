extends RefCounted
## s664 (dev only): `--s664-test` sends Vesk at the dock cranes' drums and says whether he gets inside (s664/s664_test.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--s664-test"):
		var n := Node.new(); n.set_script(load("res://scripts/level/s664/s664_test.gd")); n.name = "S664Test"; L.add_child(n)
