extends Node
## `--splash218-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): the fountain pool splashes when Vesk wades, lands,
## swings, when a shot hits the water and when a bot comes down on it; nothing happens on the column, past the lip or when Vesk is far away.
var R: Node
var _fails := 0

func _check(n: String, ok: bool) -> void:
	print("[splash218-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _ready() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _run() -> void:
	var I91 := preload("res://scripts/level/inter91/inter91.gd")
	for i in 900:
		if I91.inst != null and I91.inst.stats.ready and Game.player != null: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _frames(20)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	var c := Vector3(0, 0, 28)
	var s: Dictionary = R.stats
	var base: float = 0.7
	# far away
	pl.global_position = Vector3(0, 0.1, 400); pl.velocity = Vector3.ZERO; pl.grounded = true
	await _frames(5)
	var t0: int = s.wades + s.jumps + s.swings + s.shots + s.bots
	# wading (running across the pool top)
	for i in 14:
		pl.global_position = c + Vector3(-2.8 + 0.2 * i, base, 0.2); pl.velocity = Vector3(8, 0, 0); pl.grounded = true; pl.dash_t = 0.0; pl.since_dash = 9.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("wading splashes (%d)" % s.wades, s.wades > 0)
	# landing
	var j0: int = s.jumps
	pl.global_position = c + Vector3(2.4, base + 2.0, 0.5); pl.grounded = false; pl.velocity = Vector3(0, -14, 0)
	await _frames(3)
	pl.global_position = c + Vector3(2.4, base, 0.5); pl.grounded = true; pl.velocity = Vector3.ZERO
	await _frames(3)
	_check("jumping in splashes (%d)" % (s.jumps - j0), s.jumps > j0)
	# swing
	var w0: int = s.swings
	pl.melee_t = 0.3
	await _frames(3)
	_check("a wrench swing in the water splashes (%d)" % (s.swings - w0), s.swings > w0)
	pl.melee_t = 0.0
	# shot: on the water, on the column side, past the lip
	var h0: int = s.shots
	R._shot(c + Vector3(2.0, 0.8, 1.0), Vector3.UP)
	_check("a shot on the water splashes", s.shots == h0 + 1)
	R._shot(c + Vector3(1.2, 3.0, 0.0), Vector3(1, 0, 0))
	R._shot(c + Vector3(5.0, 0.0, 0.0), Vector3.UP)
	R._shot(c + Vector3(3.3, 1.15, 0.0), Vector3.UP)    # the rim top
	R._shot(c + Vector3(2.0, base, 1.0), Vector3(0, 0.1, 1))
	_check("shots on the column, the floor and walls do not", s.shots == h0 + 1)
	# bot landing
	var like := GDScript.new(); like.source_code = "extends Node3D\nvar dead := false\n"; like.reload()      # ears326 asks every bot if it is dead
	var fake := Node3D.new(); fake.set_script(like); fake.add_to_group("bots"); get_parent().add_child(fake)
	var b0: int = s.bots
	fake.global_position = c + Vector3(-2.2, base + 2.0, 1.0)
	R._bot_t = 0.0; await _frames(2)
	fake.global_position = c + Vector3(-2.2, base + 0.05, 1.0)
	R._bot_t = 0.0; await _frames(2)
	_check("a bot coming down on the water splashes (%d)" % (s.bots - b0), s.bots == b0 + 1)
	fake.queue_free()
	# nothing on the floor around the rim
	var t1: int = s.wades + s.jumps + s.swings
	for i in 10:
		pl.global_position = c + Vector3(4.5, 0.0, 0.2 * i); pl.velocity = Vector3(8, 0, 0); pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("walking round the rim on the floor stays dry", s.wades + s.jumps + s.swings == t1)
	# the pool is a real basin: Vesk stands on the floor 0.7 up (not the old 1.15 slab) and can jump out over the rim
	await _frames(2)
	var space := pl.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(2.0, 3.0, 0), c + Vector3(2.0, -1.0, 0)); q.collision_mask = 1
	var hit := space.intersect_ray(q)
	_check("floor in the pool at 0.7 m", not hit.is_empty() and absf(hit.position.y - 0.7) < 0.05)
	q = PhysicsRayQueryParameters3D.create(c + Vector3(3.3, 3.0, 0), c + Vector3(3.3, -1.0, 0)); q.collision_mask = 1
	hit = space.intersect_ray(q)
	_check("rim wall 1.15 m", not hit.is_empty() and absf(hit.position.y - 1.15) < 0.05)
	pl.set_physics_process(true); Game.input_locked = false
	pl.global_position = c + Vector3(2.4, 0.75, 0.0); pl.velocity = Vector3.ZERO
	await _frames(20)
	var y0: float = pl.global_position.y
	pl.velocity = Vector3(5.5, 9.4, 0.0); pl.grounded = false
	var top := 0.0
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		top = maxf(top, pl.global_position.y)
		pl.velocity.x = maxf(pl.velocity.x, 4.0)
	var rr := Vector2(pl.global_position.x - c.x, pl.global_position.z - c.z).length()
	_check("Vesk jumps out of the pool onto / over the rim (y %.2f, r %.2f, peak %.2f)" % [pl.global_position.y, rr, top], top > 1.4 and rr > 3.0)
	# cam188's lens guard still holds with Vesk wading: the lens is never inside the bowl / pool zone
	var Guard := preload("res://scripts/level/cam188/lens_guard.gd")
	if not Guard.ready: Guard.setup(Game.level)
	pl.set_physics_process(false); Game.input_locked = true
	var cam = Game.cam
	var bad := 0; var tot := 0
	for ang in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]:
		for pit in [-0.9, -0.4, 0.0, 0.4]:
			pl.global_position = c + Vector3(cos(ang) * 2.85, 0.7, sin(ang) * 2.85); pl.velocity = Vector3.ZERO; pl.grounded = true
			cam.yaw = ang + PI; cam.pitch = pit
			if cam.has_method("snap"): cam.snap(pl)
			await _frames(4)
			var lens: Vector3 = cam.arm.global_transform * Vector3(0, 0, cam.arm.spring_length)
			tot += 1
			if Guard.inside(lens): bad += 1
	_check("cam188 lens guard: lens never in the fountain zone with Vesk wading (%d/%d bad)" % [bad, tot], Guard.ready and bad == 0)
	_check("no collision under it", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	print("[splash218-test] ", s, " ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
