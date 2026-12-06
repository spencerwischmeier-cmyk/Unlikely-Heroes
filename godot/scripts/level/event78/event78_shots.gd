extends Node
## `--event78-shots=<prefix>` (xvfb, gl_compatibility, --no-cutscenes --no-bots): stills of the fruit net, the fountain,
## the bell with its tug and the lit lamps. Dev helper for event78.
var E: Node3D
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[event78-shots] saved ", scene)

func _run() -> void:
	for i in 900:
		if E.stats.ready: break
		await get_tree().physics_frame
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	for id in ["fruit", "valve", "bell", "lamps", "lift", "kite"]:
		if not E.M.has(id): continue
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
		await get_tree().create_timer(2.6 if id != "lamps" else 3.2).timeout
		await _snap(id)
	get_tree().quit()
