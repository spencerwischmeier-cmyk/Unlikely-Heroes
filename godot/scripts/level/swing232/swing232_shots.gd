extends Node
## `--swing232-shots=<prefix>` (xvfb-run, gl_compatibility): stills of four hook rings seen from the ledge a player swings from.
var prefix := ""
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var L = Game.level
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	Game.input_locked = true
	var pl = Game.player
	pl.set_physics_process(false)
	for hi in [1, 3, 5, 6]:
		var h: Node3D = L.hooks[hi]
		var hp: Vector3 = h.global_position
		pl.global_position = hp + Vector3(-9.0 if hi < 6 else 9.0, -6.0, 3.0); pl.velocity = Vector3.ZERO
		var d: Vector3 = hp - pl.global_position
		Game.cam.yaw = atan2(d.x, d.z); pl.face_yaw = Game.cam.yaw
		for i in 70:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_hook%d.png" % [prefix, hi])
		print("[swing232-shots] saved hook ", hi)
	get_tree().quit()
