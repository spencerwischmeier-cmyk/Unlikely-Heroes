extends Node
## `--cam92-shots=<prefix>` (xvfb, gl_compatibility, with --no-cutscenes --no-bots --save=<name>): the follow camera at the spots the
## beta video showed blocked (a Plaza market corner, the Junkyard), and the view a few seconds after the Plaza is cleared with the
## view left pointing up. Run once with and once without `--no-cam92` for before / after. Dev helper.
var prefix := ""
const SPOTS := {
	plaza_stall = [Vector3(12, 0.05, 16), 4.49],
	plaza_pole = [Vector3(-8.5, 0.05, 41.0), 3.14],
	plaza_bonsai = [Vector3(-14.0, 0.05, 32.5), 1.57],
	junk_pile = [Vector3(-8, 0.05, 119), 4.49],
}

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[cam92-shots] saved ", scene, " at ", Time.get_ticks_msec() / 1000, " s")

func _run() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	var pl = Game.player; var cam = Game.cam
	Game.input_locked = true
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam92-only="): only = a.substr(13)
	for k in SPOTS:
		if only != "" and only != k: continue
		var s: Array = SPOTS[k]
		pl.global_position = s[0]; pl.velocity = Vector3.ZERO; pl.face_yaw = s[1]
		cam.yaw = s[1]; cam.pitch = -0.08; cam.look_idle = 9.0
		cam.snap(pl)
		await _wait(45)
		print("[cam92-shots] ", k, " boom %.2f len %.2f lens-to-Vesk %.2f yaw %.2f pitch %.2f locked %s screen %s behind %s fades %s stats %s" % [cam.arm.spring_length, cam._boom_len, cam.camera.global_position.distance_to(pl.global_position + Vector3(0, 1.0, 0)), cam.yaw, cam.pitch, Game.input_locked, cam.camera.unproject_position(pl.global_position + Vector3(0, 1.0, 0)), cam.camera.is_position_behind(pl.global_position), (cam._c92._act.map(func(e): return [snappedf(e.k, 0.01), e.ms.size()]) if cam._c92 else -1), (cam._c92.stats if cam._c92 else {})])
		await _snap(k)
	if OS.get_cmdline_user_args().has("--cam92-cele") and (only == "" or only == "plaza_clear"):
		var c: Vector2 = Game.level.islands.plaza.get_center()
		pl.global_position = Vector3(c.x + 6.0, 0.05, c.y + 8.0); pl.velocity = Vector3.ZERO; pl.face_yaw = PI
		cam.yaw = PI; cam.pitch = 0.5; cam.look_idle = 9.0
		cam.snap(pl)
		Game.input_locked = false
		Game.zone_cleared.emit("plaza")
		await _wait(150)
		await _snap("plaza_clear")
	get_tree().quit()
