extends Node
## finds496 stills (`--finds496-shots=<dir>`, xvfb GL compat, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>, --fixed-fps 10;
## `--finds496-only=a,b`): at each spot one picture at the height of the beat, one looking out at the view
## (`--finds496-before`: one before the lamp too).
var dir := ""
var only: PackedStringArray = []
var before := OS.get_cmdline_user_args().has("--finds496-before")

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds496-shots="): dir = a.substr(17)
		elif a.begins_with("--finds496-only="): only = a.substr(16).split(",")
	_run.call_deferred()

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, n], 0.88)
	print("[finds496-shots] ", n)

func _aim(p: Vector3) -> void:
	var v: Vector3 = Game.player.global_position
	Game.cam.yaw = atan2(p.x - v.x, p.z - v.z)
	Game.player.set("face_yaw", Game.cam.yaw)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f: Node = Game.level.get_node("Finds496")
	f.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 40: await get_tree().process_frame
	Game.complete("dodger_launch")
	for s in f.spots:
		if not only.is_empty() and not only.has(s.id): continue
		# he stands beside the washer, with the lamp off to his side, so his back does not hide it
		var away: Vector3 = s.pos - s.lamp; away.y = 0.0; away = away.normalized().rotated(Vector3.UP, 1.1) * 0.7
		var at := Vector3(s.pos.x + away.x, s.floor + 0.05, s.pos.z + away.z)
		Game.player.global_position = at; Game.player.velocity = Vector3.ZERO; Game.player.set("respawn_pos", at)
		_aim(s.pos * 2.0 - at); Game.cam.yaw = atan2(-away.x - away.z, -away.z + away.x); Game.cam.pitch = -0.3
		if Game.cam.has_method("snap"): Game.cam.snap(Game.player)
		for i in 6: await get_tree().process_frame
		if before: await _snap(s.id + "_0_before")
		f.process_mode = Node.PROCESS_MODE_INHERIT
		if not s.lit: f._light_up(s)
		f._start(s)
		while f.t < 1.15: await get_tree().process_frame
		await _snap(s.id + "_1_lamp")
		f._looked = true; f._next = 0.0; f._target = f._find_in_sight()      # (somebody is always talking to a Vesk who jumps about)
		if f._target != Vector3.INF:
			_aim(f._target); Game.cam.yaw += 0.35; Game.cam.pitch = -0.05
			while f._g < 0.4 and not f.cur.is_empty() and f.t < 4.0: await get_tree().process_frame
			var c := get_viewport().get_camera_3d()
			print("[finds496-shots] target ", f._target, " on screen ", c.unproject_position(f.glint.global_position), " g ", f._g, " scale ", f.glint.scale.x)
			await _snap(s.id + "_2_view")
		f._end(); f.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().quit()
