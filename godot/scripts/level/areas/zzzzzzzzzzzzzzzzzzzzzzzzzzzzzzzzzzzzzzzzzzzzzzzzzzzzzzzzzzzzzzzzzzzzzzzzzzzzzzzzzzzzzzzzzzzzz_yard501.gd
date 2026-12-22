extends RefCounted
## yard501: late file. The checkpoint booth's finish (yard501.gd, `--no-yard501` = off). Dev stills: `--yard501-shots=<dir>` (yard501_shots.gd).
static func build(L) -> void:
	const Y := preload("res://scripts/level/yard501/yard501.gd")
	if Y.pc(): load("res://scripts/level/yard501/yard501_booth.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--yard501-shots="):
			var n := Node.new(); n.set_script(load("res://scripts/level/yard501/yard501_shots.gd")); n.name = "Yard501Shots"; L.add_child(n)
		elif a == "--yard501-test":
			var t := Node.new(); t.set_script(load("res://scripts/level/yard501/yard501_test.gd")); t.name = "Yard501Test"; L.add_child(t)
