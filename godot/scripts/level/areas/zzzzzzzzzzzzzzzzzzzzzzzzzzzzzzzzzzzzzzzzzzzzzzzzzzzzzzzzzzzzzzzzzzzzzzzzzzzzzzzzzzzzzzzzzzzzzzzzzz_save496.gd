extends RefCounted
## save496: save / Continue checks in the middle of City Runs, side jobs and rail rides.
## `--save496-test[=case,case]` runs scripts/level/save496/save496_test.gd.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save496-test"):
			var t: Node = load("res://scripts/level/save496/save496_test.gd").new(); t.name = "Save496Test"
			L.add_child(t)
