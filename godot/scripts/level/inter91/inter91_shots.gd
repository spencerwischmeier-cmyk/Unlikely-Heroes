extends Node
## `--inter91-shots=<prefix>` (xvfb, gl_compatibility, with --no-cutscenes --no-bots): stills of Vesk wading the garden pond, leaves
## shaken loose from a tree, the junkyard clothesline before and after he runs past, and a generator coughing sparks. Dev helper.
var R: Node3D
var prefix := ""
var only: Array = []
var _cam: Camera3D

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[inter91-shots] saved ", scene)

## a free camera (the follow camera hides things behind pillars and trees)
func _look(pos: Vector3, tgt: Vector3) -> void:
	if _cam == null:
		_cam = Camera3D.new(); _cam.fov = 55; get_parent().add_child(_cam)
	_cam.current = true
	_cam.global_position = pos
	_cam.look_at(tgt)

func _face(dir: Vector3) -> void:
	Game.cam.yaw = atan2(dir.x, dir.z)
	Game.player.face_yaw = atan2(dir.x, dir.z)
	if Game.cam.has_method("snap"): Game.cam.snap(Game.player)

func _put(p: Vector3, dir: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.grounded = true; pl.dash_t = 0.0; pl.since_dash = 9.0
	_face(dir)
	R._near_clock = 0.0
	await _wait(40)

## run along `dir` from `p`, taking a still `snap_at` steps in (the camera sits `side` to the right and `up` above the spot he is at then)
func _run_dir(p: Vector3, dir: Vector3, n: int, snap_at: int, scene: String, side := 4.0, up := 1.6, back := 1.0) -> void:
	var pl = Game.player
	await _put(p, dir)
	var right := dir.cross(Vector3.UP).normalized()
	for i in n:
		pl.global_position += dir * 0.22
		pl.velocity = dir * 14.0; pl.grounded = true; pl.dash_t = 0.1; pl.since_dash = 0.0
		var pp: Vector3 = pl.global_position
		_look(pp + right * side - dir * back + Vector3(0, up, 0), pp + dir * 1.0 + Vector3(0, 1.0, 0))
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if i == snap_at: await _snap(scene)
	pl.velocity = Vector3.ZERO; pl.dash_t = 0.0; pl.since_dash = 9.0

func _want(n: String) -> bool:
	return only.is_empty() or only.has(n)

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	if _want("wade"):
		# the koi pond in the conservatory
		var w: Dictionary = R._waters[0]
		for cand in R._waters: if cand.round: w = cand
		var c: Vector3 = w.c
		await _run_dir(c + Vector3(-1.5, 0.12, 0.0), Vector3(1, 0, 0), 18, 9, "wade", 1.6, 3.0, 2.2)
	if _want("leaves"):
		# the tree standing most on its own (not in the conservatory dome)
		var t: Dictionary = R._trees[0]
		var far := 0.0
		for a in R._trees:
			var nn := 1e9
			for b in R._trees: if a != b: nn = minf(nn, (a.crown as Vector3).distance_to(b.crown))
			if nn > far: far = nn; t = a
		var tc: Vector3 = t.crown
		t.cd = 0.0
		await _run_dir(Vector3(tc.x, (t.base as Vector3).y + 0.1, tc.z - 5.0), Vector3(0, 0, 1), 36, 99, "leaves", 4.5, 2.2, 1.5)
		# the shake itself: a still from the front of the crown a moment after
		t.cd = 0.0
		_look(tc + Vector3(0, -1.0, -5.5), tc + Vector3(0, -0.8, 0))
		R._shake_tree(t, 1.0)
		await _wait(22)
		await _snap("leaves")
	if _want("laundry"):
		var sw: Dictionary = {}
		for s in R._sw:
			var nd: Node3D = s.node
			if nd.get_child_count() > 0 and nd.get_child(0) is MeshInstance3D and ((nd.get_child(0) as MeshInstance3D).mesh is BoxMesh) and absf(((nd.get_child(0) as MeshInstance3D).mesh as BoxMesh).size.x - 0.03) < 0.001:
				sw = s; break
		if not sw.is_empty():
			var at: Vector3 = (sw.node as Node3D).global_position
			var fl := at + Vector3(0, -2.4, 0)
			await _put(fl + Vector3(-4.5, 0, -4.0), Vector3(0, 0, 1))
			_look(fl + Vector3(-6.5, 1.6, 0.0), at + Vector3(0, -0.8, 1.5))
			await _wait(4)
			await _snap("laundry_before")
			await _run_dir(fl + Vector3(-4.5, 0, -3.0), Vector3(0, 0, 1), 20, 11, "laundry_after", 1.0, 1.6, 4.0)
	if _want("machine"):
		var m: Dictionary = R._machines[0]
		for q in R._machines: if q.hum: m = q; break
		var mp: Vector3 = m.pos
		await _put(mp + Vector3(-3.2, -0.8, 1.0), Vector3(1, 0, -0.3).normalized())
		_look(mp + Vector3(-2.6, 0.7, 3.0), mp + Vector3(0, 0.2, 0))
		for k in 3: FX.sparks(mp + Vector3(randf_range(-0.4, 0.4), 0.5, 0.4), Color(1.0, 0.85, 0.5), 10, 3.5)
		pl.global_position = mp + Vector3(-1.8, 1.6, 0.4); pl.grounded = false; pl.velocity = Vector3(0, -16, 0)
		await _wait(2)
		pl.global_position = mp + Vector3(-1.8, -0.8, 0.4); pl.grounded = true; pl.velocity = Vector3.ZERO
		await _wait(3)
		await _snap("machine")
	get_tree().quit()
