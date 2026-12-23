extends RefCounted
## g843: the painted light under a post lamp goes with the lamp when it swings (level/g843/g843.gd). PC tier, `--no-g843`.
static func build(L) -> void:
	preload("res://scripts/level/g843/g843.gd").build(L)
	for a in OS.get_cmdline_user_args():
		if a == "--g843-test" or a.begins_with("--g843-hold="):
			var t: Node = load("res://scripts/level/g843/g843_test.gd").new()
			if a != "--g843-test":
				var s := a.substr(12).split(":"); t.hold = float(s[0]); t.yaw = float(s[1]) if s.size() > 1 else 0.0
			L.add_child(t)
