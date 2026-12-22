extends RefCounted
## save495: save / Continue gaps after the December layers (scripts/level/save495/save495.gd lists the fixes). `--no-save495`
## turns them off; `--save495-test[=case,case]` runs scripts/level/save495/save495_test.gd (every zone and checkpoint).
static func build(L) -> void:
	if ResourceLoader.exists("res://scripts/level/save495/save495.gd"):
		var n: Node = load("res://scripts/level/save495/save495.gd").new(); n.name = "Save495"
		L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save495-test"):
			var t: Node = load("res://scripts/level/save495/save495_test.gd").new(); t.name = "Save495Test"
			L.add_child(t)
