extends RefCounted
## fix354: beta pass 48 follow-ups (scripts/level/fix354/). Late file. `--no-fix354` leaves the game changes out.
## `--fix354-log` = fly339's logger plus what fly339's occupancy map knew at each pass into a mesh (fix354_log.gd; use it in place of
## `--fly339-log`, same `--fly339-tag=`).
const CAM := preload("res://scripts/level/fix354/fix354_cam.gd")
static func build(L) -> void:
	if CAM.on():
		var c: Node = CAM.new(); c.name = "Fix354Cam"; L.add_child(c)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix354-who="):
			var w: Node = load("res://scripts/level/fix354/fix354_who.gd").new(); w.name = "Fix354Who"; L.add_child(w); break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix354-stage="):
			var g2: Node = load("res://scripts/level/fix354/fix354_stage.gd").new(); g2.name = "Fix354Stage"; L.add_child(g2); break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix354-dstill="):
			var ds: Node = load("res://scripts/level/fix354/fix354_dstill.gd").new(); ds.name = "Fix354DStill"; L.add_child(ds); break
	if OS.get_cmdline_user_args().has("--fix354-prebuild"):
		var b: Node = load("res://scripts/level/fix354/fix354_prebuild.gd").new(); b.name = "Fix354Prebuild"; L.add_child(b)
	if OS.get_cmdline_user_args().has("--fix354-crate-test"):
		var t: Node = load("res://scripts/level/fix354/fix354_crate_test.gd").new(); t.name = "Fix354CrateTest"; L.add_child(t)
	if OS.get_cmdline_user_args().has("--fix354-log"):
		var g: Node = load("res://scripts/level/fix354/fix354_log.gd").new(); g.name = "Fix354Log"
		L.add_child(g)
