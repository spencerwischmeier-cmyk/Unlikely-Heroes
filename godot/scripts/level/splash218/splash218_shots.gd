extends Node
## `--splash218-shots=<prefix>` (xvfb, gl_compatibility, --no-cutscenes --no-bots): stills of Vesk running through the fountain pool, landing in it,
## swinging the wrench in it and a shot splashing on it. Dev helper.
var R: Node
var prefix := ""
var _cam: Camera3D
const C := Vector3(0, 0.7, 28)

func _ready() -> void: _run.call_deferred()
func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[splash218-shots] saved ", scene)
func _look(pos: Vector3, tgt: Vector3) -> void:
	if _cam == null:
		_cam = Camera3D.new(); _cam.fov = 55; get_parent().add_child(_cam)
	_cam.current = true; _cam.global_position = pos; _cam.look_at(tgt)

func _run() -> void:
	var I91 := preload("res://scripts/level/inter91/inter91.gd")
	for i in 900:
		if I91.inst != null and I91.inst.stats.ready and Game.player != null: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _wait(30)
	if OS.get_cmdline_user_args().has("--splash218-probe"):
		for m in Game.level.find_children("Mesh_0", "MeshInstance3D", true, false):
			if not String(Game.level.get_path_to(m)).contains("fountain"): continue
			var mm := m as MeshInstance3D
			var tm := mm.mesh.generate_triangle_mesh()
			var inv := mm.global_transform.affine_inverse()
			for r in [2.5,2.6,2.7,2.8,2.9,3.0,3.1,3.2,3.3,3.4,3.5,3.6,3.7]:
				var out := "r %.1f:" % r
				for y0 in [0.6, 1.1, 1.5]:
					var o := Vector3(r, y0, 28.0)
					var h := tm.intersect_ray(inv * o, inv.basis * Vector3.DOWN)
					out += "  from %.1f -> %s" % [y0, "%.2f" % (mm.global_transform * (h.position as Vector3)).y if not h.is_empty() else "none"]
				print("[splash218-probe] ", out)
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	# run through the pool
	var dir := Vector3(1, 0, 0)
	pl.face_yaw = atan2(dir.x, dir.z)
	for i in 22:
		pl.global_position = C + Vector3(-1.2 + 0.11 * i, 0.0, 2.7)
		pl.velocity = dir * 14.0; pl.grounded = true; pl.dash_t = 0.1; pl.since_dash = 0.0
		_look(pl.global_position + Vector3(-1.6, 2.3, 3.6), pl.global_position + Vector3(0.2, 0.9, 0))
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if i == 14: await _snap("run")
	# land in it
	pl.velocity = Vector3.ZERO; pl.dash_t = 0.0; pl.since_dash = 9.0
	await _wait(60)
	pl.global_position = C + Vector3(0.8, 3.0, 2.7); pl.grounded = false; pl.velocity = Vector3(0, -16, 0)
	await _wait(2)
	pl.global_position = C + Vector3(0.8, 0.0, 2.7); pl.grounded = true; pl.velocity = Vector3.ZERO
	_look(C + Vector3(-1.2, 2.6, 6.6), C + Vector3(0.8, 1.0, 2.7))
	await _wait(2)
	await _snap("land")
	# a shot on the water and a bot-sized splash
	await _wait(50)
	R._shot(C + Vector3(-1.0, 0.2, 2.6), Vector3.UP)
	R._cd = 0.0
	R._splash(C + Vector3(-0.2, 0.21, 2.7), 1.2, true)
	R._cd = 0.0
	R._splash(C + Vector3(-1.3, 0.21, 2.5), 1.0, true)
	_look(C + Vector3(-0.5, 2.3, 6.4), C + Vector3(-0.7, 1.0, 2.7))
	await _wait(2)
	await _snap("shot")
	get_tree().quit(0)
