extends Node
## `--event78-shots=<prefix>` (xvfb, gl_compatibility, --no-cutscenes --no-bots): stills of the fruit net, the fountain,
## the bell with its tug and the lit lamps. Dev helper for event78.
var E: Node3D
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[event78-shots] saved ", scene)

func _run() -> void:
	for i in 900:
		if E.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	for id in ["fruit", "valve", "bell", "lamps", "lift", "kite"]:
		if not E.M.has(id): continue
		var only := ""
		for a in OS.get_cmdline_user_args(): if a.begins_with("--event78-only="): only = a.substr(15)
		if only != "" and only != id: continue
		var m: Dictionary = E.M[id]
		var dir: Vector3 = (m.root as Node3D).global_basis * Vector3(0, 0, 1)
		pl.global_position = (m.pos as Vector3) + dir * 5.5 + Vector3(0, 0.1, 0)
		var look := -dir
		Game.cam.yaw = atan2(look.x, look.z); pl.face_yaw = Game.cam.yaw
		if Game.cam.has_method("snap"): Game.cam.snap(pl)
		await _wait(30)
		if id == "lift":
			pl.grounded = false; pl.slam = 2
			await _wait(2)
			pl.slam = 0; pl.grounded = true
		else:
			(E.M[id].hit as Node).call("damage", 1.0, (m.pos as Vector3) + Vector3(0, 1, 0), Vector3.FORWARD)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.6 if id != "lamps" else 3.2): return
		if id == "bell":
			var tg: Node3D = m.tug
			print("[event78-shots] rect ", E.get_parent().islands.pier_a, " out ", (m.root as Node3D).global_basis * Vector3(0, 0, -1), " bell ", (m.root as Node3D).global_position, " tug ", tg.global_position, " vis ", tg.visible)
			var cm: Camera3D = Game.cam.camera
			var rq := PhysicsRayQueryParameters3D.create(cm.global_position, tg.global_position); rq.collision_mask = 0xFFFFB
			var rh := cm.get_world_3d().direct_space_state.intersect_ray(rq)
			print("[event78-shots] cam ", cm.global_position, " frustum ", cm.is_position_in_frustum(tg.global_position), " screen ", cm.unproject_position(tg.global_position), " block ", rh.get("collider"), " tugvis ", tg.visible, " ", tg.global_position)
		await _snap(id)
		if id == "bell":     # and the view from the bell itself
			var tg2: Node3D = m.tug
			var c2 := Camera3D.new(); add_child(c2)
			var bp2: Vector3 = (m.root as Node3D).global_position + Vector3(0, 2.2, 0)
			var back: Vector3 = (m.root as Node3D).global_basis * Vector3(0, 0, 1) * 7.0 + Vector3(0, 1.5, 0)
			c2.global_position = bp2 + back; c2.fov = 70.0
			c2.look_at(tg2.global_position, Vector3.UP); c2.current = true
			await _wait(4)
			print("[event78-shots] bell view: tug ", tg2.global_position, " vis ", tg2.visible)
			await _snap("bellview")
	get_tree().quit()
