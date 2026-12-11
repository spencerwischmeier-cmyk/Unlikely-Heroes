extends Node
## weapon138 dev helper: `--weapon138-shots=<prefix>` (xvfb, gl_compatibility, --no-title --no-cutscenes --no-capture --save=x).
## Fires the held blaster at a roller bot (frames w/ "bot") then at a wall ("wall"), saving numbered frames
## <prefix>_<set>_NN.png at slow motion; tools/ can sheet them. `--w138-wpn=<id>` picks the weapon.
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _run() -> void:
	for i in 1200:
		if Game.player != null and Game.combat != null and Game.level != null: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _wait(60)
	var pl = Game.player
	Game.input_locked = false
	var wid := "arc_lancer"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w138-wpn="): wid = a.substr(12)
	if wid != "arc_lancer": Game.combat.equip(wid)
	var c: Vector2 = Game.level.islands.plaza.get_center()
	var base: Vector3 = pl.global_position
	var yaw0: float = pl.cam.yaw
	for set in ["bot", "wall"]:
		pl.global_position = base; pl.velocity = Vector3.ZERO
		pl.cam.yaw = yaw0 + PI       # fix142: the way Vesk starts facing is a raised ledge; turned round it is open floor
		await _wait(30)
		var fwd: Vector3 = pl.cam.aim_dir(); fwd.y = 0.0; fwd = fwd.normalized()
		var bot: Node3D = null
		if set == "bot":
			bot = Game.main.spawn_bot("roller", base + fwd * 8.0, Rect2(c - Vector2(30, 30), Vector2(60, 60)))
			print("[weapon138-shots] roller ", bot)
			if bot: bot.set("hp", 99.0)
		await _wait(40)
		var spot: Vector3 = pl.global_position + fwd * 6.0       # fix142: the roller is held 6 m down the barrel, on the floor, so every frame has it in view
		if bot and is_instance_valid(bot): bot.global_position = spot; bot.set("velocity", Vector3.ZERO)
		Engine.time_scale = 0.3
		pl.face_yaw = atan2(fwd.x, fwd.z)
		var cam := Camera3D.new(); cam.fov = 50; Game.main.add_child(cam); cam.current = true
		Input.action_press("fire")
		for i in 14:
			var h: Node3D = pl.weapon_models[pl.held_weapon]
			var bar: Vector3 = h.global_basis.z.normalized()
			var rt := bar.cross(Vector3.UP).normalized()
			cam.global_position = h.global_position - bar * 2.4 + Vector3.UP * 0.7 + rt * 0.5
			cam.look_at(h.global_position + bar * 3.0 + Vector3.UP * 0.1)
			pl.face_yaw = atan2(fwd.x, fwd.z)
			if bot and is_instance_valid(bot):
				bot.global_position = Vector3(spot.x, bot.global_position.y, spot.z); bot.set("velocity", Vector3.ZERO)
			await _wait(2)
			if i % 5 == 0 and bot and is_instance_valid(bot): print("[weapon138-shots] bot ", bot.global_position, " vis ", bot.visible, " cam ", cam.global_position, " vesk ", pl.global_position)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%02d.png" % [prefix, set, i])
		Input.action_release("fire")
		cam.queue_free(); pl.cam.camera.current = true
		Engine.time_scale = 1.0
		if bot and is_instance_valid(bot): bot.queue_free()
		await _wait(30)
	print("[weapon138-shots] done")
	get_tree().quit()
