extends RefCounted
## i658: late file. Water answers Vesk with rings and drops on PC (scripts/level/i658/i658.gd). `--no-i658` = off.
static func build(L) -> void:
	var X := preload("res://scripts/level/i658/i658.gd")
	if X.on(): var n := Node.new(); n.set_script(X); n.name = "I658"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--i658-test"):
		var t := Node.new(); t.set_script(load("res://scripts/level/i658/i658_test.gd")); t.name = "I658Test"; L.add_child(t)
