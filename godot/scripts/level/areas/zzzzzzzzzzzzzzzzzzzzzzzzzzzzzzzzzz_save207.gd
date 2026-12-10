extends RefCounted
## save207: save / Continue robustness (scripts/level/save207/save207.gd lists the fixes). `--no-save207` turns them off;
## `--save207-test[=case,case]` runs scripts/level/save207/save207_test.gd (quit at awkward moments, then Continue).
static func build(L) -> void:
	var n: Node = load("res://scripts/level/save207/save207.gd").new(); n.name = "Save207"
	L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save207-test"):
			var t: Node = load("res://scripts/level/save207/save207_test.gd").new(); t.name = "Save207Test"
			L.add_child(t)
