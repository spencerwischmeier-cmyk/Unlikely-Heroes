extends Node
## `--trav153-shots=<prefix>` (xvfb-run, gl_compatibility): stills of three re-seated grind rails and a targeted hook ring.
var prefix := ""
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var L = Game.level
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	Game.input_locked = true
	Game.player.set_physics_process(false)
	var pl = Game.player
	var views: Array = []
	for ri in [0, 1, 2]:
		var r: Dictionary = L.rails[ri]
		var mid: Vector3 = r.path.to_global(r.curve.sample_baked(r.length * 0.5))
		var a: Vector3 = r.path.to_global(r.curve.sample_baked(r.length * 0.4)); var b: Vector3 = r.path.to_global(r.curve.sample_baked(r.length * 0.6))
		var side := (b - a).cross(Vector3.UP).normalized()
		views.append([mid + side * 7.0 + Vector3(0, 0.3, 0), mid, "rail%d" % ri])
	var h: Node3D = L.hooks[5]
	views.append([h.global_position + Vector3(0, -8.0, 0) + Vector3(5, 0, 5), h.global_position, "hook"])
	for v in views:
		var fl: Vector3 = pl.global_position
		pl.global_position = v[0]; pl.velocity = Vector3.ZERO
		var d: Vector3 = v[1] - v[0]
		Game.cam.yaw = atan2(d.x, d.z); pl.face_yaw = Game.cam.yaw
		for i in 90:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image(); img.save_png("%s_%s.png" % [prefix, v[2]])
		print("[trav153-shots] saved ", v[2])
	get_tree().quit()
