extends RefCounted
## i659: late file. The plants that still ignored Vesk give way to him on PC (scripts/level/i659/i659.gd). `--no-i659` = off.
static func build(L) -> void:
	preload("res://scripts/level/i659/i659.gd").early(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--i659-census="):
			var n := Node.new(); n.set_script(load("res://scripts/level/i659/i659_census.gd")); n.name = "I659Census"; n.set("out", a.substr(14)); L.add_child(n)
		if a == "--i659-test" or a.begins_with("--i659-shots="):
			var n := Node.new(); n.set_script(load("res://scripts/level/i659/i659_test.gd")); n.name = "I659Test"; n.set("prefix", a.get_slice("=", 1) if a.contains("=") else ""); L.add_child(n)
