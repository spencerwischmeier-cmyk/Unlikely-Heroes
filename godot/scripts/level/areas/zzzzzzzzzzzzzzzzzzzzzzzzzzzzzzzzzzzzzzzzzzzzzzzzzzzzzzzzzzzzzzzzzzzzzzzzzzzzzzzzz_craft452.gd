extends RefCounted
## craft452: late file. Air traffic and sky craft move believably (scripts/level/craft452/craft452.gd has the list).
## `--no-craft452` turns the fixes off. `--craft452-log=<tsv>` (dev) logs every moving craft.

static func build(L) -> void:
	var C := load("res://scripts/level/craft452/craft452.gd")
	if C.ON:
		var c: Node = C.new(); c.name = "Craft452"; c.set("L", L); L.add_child(c)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--craft452-log="):
			var n: Node = load("res://scripts/level/craft452/craft452_log.gd").new(); n.name = "Craft452Log"; L.add_child(n)
		if a.begins_with("--craft452-shots="):
			var s: Node = load("res://scripts/level/craft452/craft452_shots.gd").new(); s.name = "Craft452Shots"; s.set("L", L); L.add_child(s)
