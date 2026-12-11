extends Node
## `--sky208-shots=<prefix>` (xvfb, gl_compatibility, --no-title --no-cutscenes --no-bots): stills of the sky traffic from
## ground viewpoints. Dev helper.
var L: Node3D
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _shot(name_: String, cam_pos: Vector3, target: Vector3, fov := 60.0) -> void:
	var cam: Camera3D = get_node_or_null("ShotCam")
	if cam == null:
		cam = Camera3D.new(); cam.name = "ShotCam"; add_child(cam)
	cam.fov = fov; cam.current = true
	cam.global_position = cam_pos; cam.look_at(target)
	for i in 6:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, name_])

func _run() -> void:
	for i in 3000:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var S0: Node = L.get_node_or_null("Sky208")
		if i > 120 and S0 != null and S0.stats.ready: break
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	var l70: Node = null
	for c in L.get_children():
		if c.get("cars") != null and c.get("gulls") != null and c.get("flags") != null: l70 = c
	var A: Node = L.find_child("DocksAnim", true, false)
	var S: Node = L.get_node_or_null("Sky208")
	# 1: a sky car over the plaza roofs
	var c0: Dictionary = l70.cars[0]
	c0.u = 0.4
	var p: Vector3 = (c0.a as Vector3).lerp(c0.b, 0.4)
	pl.global_position = Vector3(p.x, 0.1, p.z + 28.0)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _shot("car", Vector3(p.x - 30, 4.0, p.z + 30.0), p + Vector3(0, 4, 0))
	# 2: a sky car at the edge of its show distance (it should be shrinking, not popping)
	var c2: Dictionary = l70.cars[2]
	c2.u = 0.5
	var q: Vector3 = (c2.a as Vector3).lerp(c2.b, 0.5)
	pl.global_position = Vector3(q.x + 135.0, 0.1, q.z)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _shot("edge", Vector3(q.x + 100, 8.0, q.z), q + Vector3(0, 6, 0), 50.0)
	# 3: far airship lane from the docks pier
	pl.global_position = Vector3(60, 3, -10)
	var ln: Dictionary = A.lanes[0]
	ln.u = 0.544
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _shot("lane", Vector3(60, 6, -10), Vector3(90, 33, -150), 55.0)
	# 4: a route airship orbit seen from the plaza
	var R: Node = L.find_child("RouteLife", true, false)
	var sp: Array = R.ships[0]
	await _shot("orbit", Vector3(0, 6, 0), (sp[0] as Node3D).global_position, 55.0)
	get_tree().quit(0)
