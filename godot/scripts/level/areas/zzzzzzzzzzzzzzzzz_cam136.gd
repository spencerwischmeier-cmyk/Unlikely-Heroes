extends RefCounted
## cam136: Crane Bot fight camera (scripts/level/cam136/cam136.gd, called from camera_rig.gd; `--no-cam136` = off).
## `--cam136-test` (with `--enemy-test=boss --et-bot`) turns the view away from the boss now and then and checks it comes back
## (scripts/level/cam136/cam136_test.gd). Dev only.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--cam136-test"):
		var t: Node = load("res://scripts/level/cam136/cam136_test.gd").new(); t.name = "Cam136Test"
		L.add_child(t)
