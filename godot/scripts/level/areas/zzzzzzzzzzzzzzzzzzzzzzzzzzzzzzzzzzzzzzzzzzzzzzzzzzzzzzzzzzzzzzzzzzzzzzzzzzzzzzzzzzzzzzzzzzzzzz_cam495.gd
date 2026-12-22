extends RefCounted
## cam495: late file. Dev only here: the tight-place camera logger / tour (`--cam495-log=`, `--cam495-tour=`,
## scripts/level/cam495/cam495_log.gd). The fixes themselves are called from camera_rig.gd (`--no-cam495`).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam497-dump=") or a.begins_with("--cam497-props="): L.add_child(load("res://scripts/level/cam497/cam497_probe.gd").new()); break
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam495-shots="): L.add_child(load("res://scripts/level/cam495/cam495_shots.gd").new()); break
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam496-walls="): L.add_child(load("res://scripts/level/cam496/cam496_walls.gd").new()); break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam495-log=") or a.begins_with("--cam495-tour="):
			var n: Node = load("res://scripts/level/cam495/cam495_log.gd").new(); n.name = "Cam495Log"
			L.add_child(n)
			break
