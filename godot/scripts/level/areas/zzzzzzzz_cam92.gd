extends RefCounted
## cam92: late file. Adds the headless check (`--cam92-test`, scripts/level/cam92/cam92_test.gd) and the stills tool
## (`--cam92-shots=<prefix>`, cam92_shots.gd); the camera itself is scripts/camera_rig.gd + scripts/level/cam92/cam92.gd
## (`--no-cam92` turns the new behaviour off).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--cam92-test"):
		var t: Node = load("res://scripts/level/cam92/cam92_test.gd").new(); t.name = "Cam92Test"
		L.add_child(t)
	for a in args:
		if a.begins_with("--cam92-shots="):
			var sh: Node = load("res://scripts/level/cam92/cam92_shots.gd").new(); sh.name = "Cam92Shots"; sh.prefix = a.substr(14)
			L.add_child(sh)
