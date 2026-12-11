extends Node
## `--react-shots=<prefix>` (windowed or xvfb, gl_compatibility, with --no-cutscenes --no-bots): saves a few mid-reaction stills
## of the reactive props (<prefix>_<scene>.png) and quits. Dev helper for react44.

var R: Node3D
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[react-shots] saved ", scene)

## the knock/bend item with the most neighbours within 2.5 m among `subs`, near `around`
func _dense(subs: Array, around: Vector3, rad: float) -> Dictionary:
	var best := {}; var bs := -1
	for it in R.items:
		if not (it.sub in subs) or (it.home as Vector3).distance_to(around) > rad: continue
		var sc := 0
		for o in R.items:
			if o != it and (o.home as Vector3).distance_to(it.home) < 2.5: sc += 1
		if sc > bs: bs = sc; best = it
	return best

## the prop of `sub` with the most open space around it (for a clean view)
func _roomiest(sub: String) -> Dictionary:
	var ss := R.get_world_3d().direct_space_state
	var best := {}; var bs := -1
	for it in R.items:
		if it.sub != sub: continue
		var sc := 0
		for k in 12:
			var d := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * 7.0
			for h in [0.8, 2.0]:
				var o: Vector3 = it.home + Vector3(0, h - 2.4, 0)
				if ss.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d)).is_empty(): sc += 1
		if sc > bs: bs = sc; best = it
	return best

## a heading along which there is room: `back` m clear behind the point (for the camera) and `ahead` m in front
func _open_dir(p: Vector3, back: float, ahead: float, prefer: Vector3) -> Vector3:
	var ss := R.get_world_3d().direct_space_state
	var best := prefer; var bs := -9.0
	for k in 16:
		var d := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
		var ok := 0.0
		for seg in [[-d * back, 1.0], [d * ahead, 1.0]]:
			for h in [0.6, 1.6]:
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, h, 0), p + Vector3(0, h, 0) + seg[0])
				if ss.intersect_ray(q).is_empty(): ok += 1.0
		ok += 0.3 * d.dot(prefer)
		if ok > bs: bs = ok; best = d
	return best

func _face(dir: Vector3) -> void:
	Game.cam.yaw = atan2(dir.x, dir.z)
	Game.player.face_yaw = atan2(dir.x, dir.z)
	if Game.cam.has_method("snap"): Game.cam.snap(Game.player)

func _dash_through(it: Dictionary, dir: Vector3, lead: float, steps: int) -> void:
	var pl = Game.player
	pl.global_position = (it.home as Vector3) - dir * lead + Vector3(0, 0.1, 0)
	_face(dir)
	await _wait(20)
	for i in steps:
		pl.global_position += dir * 0.3
		pl.velocity = dir * 17.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	await _wait(10)
	# 1. a dash through the junk pile
	var it := _dense(["scrap", "can_red", "bucket", "pipe", "gear"], Vector3(0, 0, 135), 25.0)
	var dir := _open_dir(it.home, 8.0, 5.0, Vector3(1, 0, 0.3).normalized())
	await _dash_through(it, dir, 3.4, 15)
	await _wait(6)
	await _snap("junk_dash")
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	await _wait(8)
	# 2. a hard landing in the junk
	it = _dense(["scrap", "can_red", "bucket", "pipe", "gear", "oil"], Vector3(-20, 0, 128), 25.0)
	pl.set_physics_process(true)
	pl.velocity = Vector3.ZERO
	pl.global_position = (it.home as Vector3) + Vector3(0.8, 6.0, 0.4)
	_face(Vector3(0, 0, -1))
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if pl.grounded and pl.land_age < 0.2: break
	await _wait(9)
	await _snap("junk_land")
	pl.set_physics_process(false)
	await _wait(8)
	# 3. a shot lantern
	it = _roomiest("lamp")
	var at: Vector3 = it.home + Vector3(0, -0.4, 0)
	var sd := _open_dir(at, 8.0, 4.0, Vector3(1, 0, 0))
	pl.global_position = at - sd * 4.5
	pl.global_position.y = it.floor_y + 0.1
	_face(sd)
	await _wait(20)
	it.cd = 0.0
	var nd := Node3D.new(); Game.combat.add_child(nd); nd.global_position = at - sd * 3.0
	Game.combat.bolts.append({ node = nd, vel = sd * 55.0, life = 0.3, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
	await _wait(14)
	await _snap("lantern_shot")
	await _wait(8)
	# 4. through the garden
	it = _dense(["tuft", "shrub"], Vector3(-60, 8.8, -5), 30.0)
	dir = _open_dir(it.home, 8.0, 5.0, Vector3(1, 0, -0.4).normalized())
	await _dash_through(it, dir, 3.0, 12)
	await _wait(3)
	await _snap("garden_dash")
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	await _wait(8)
	# 5. the vending machine
	var vend := _roomiest("vend")
	var fr: Vector3 = vend.front
	pl.global_position = (vend.home as Vector3) + fr * 3.2 + Vector3(0, 0.1, 0)
	_face(-fr)
	await _wait(20)
	vend.cd = 0.0
	R.hit(vend, -fr, 1.0, vend.home)
	await _wait(16)
	await _snap("vending_can")
	get_tree().quit()
