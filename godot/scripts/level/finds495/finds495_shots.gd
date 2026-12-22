extends Node
## finds495 stills (`--finds495-shots=<dir> --finds495-views=<file>`, xvfb GL compat, with --no-title --no-bots --no-cutscenes
## --no-capture --save=<scratch>). The views file has one "name x y z tx ty tz" a line: Vesk stands at x y z and the play camera
## looks past him at tx ty tz; one png each.
var dir := ""
var file := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds495-shots="): dir = a.substr(17)
		elif a.begins_with("--finds495-views="): file = a.substr(17)
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 40: await get_tree().process_frame
	var pl: Node3D = Game.player
	for ln in FileAccess.get_file_as_string(file).split("\n", false):
		var c := ln.split(" ", false)
		if c.size() < 7: continue
		var p := Vector3(float(c[1]), float(c[2]), float(c[3])); var t := Vector3(float(c[4]), float(c[5]), float(c[6]))
		var yaw := atan2(t.x - p.x, t.z - p.z)
		pl.global_position = p; pl.velocity = Vector3.ZERO; pl.set("respawn_pos", p); pl.set("face_yaw", yaw)
		Game.cam.yaw = yaw; Game.cam.pitch = -0.15
		if Game.cam.has_method("snap"): Game.cam.snap(pl)
		for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, c[0]], 0.85)
		print("[finds495-shots] ", c[0], " vesk ", pl.global_position)
	get_tree().quit()
