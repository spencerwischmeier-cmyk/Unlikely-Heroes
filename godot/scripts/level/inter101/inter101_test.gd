extends Node
## `--inter101-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): inter101 finds the gull flocks and
## crates; a dash near a flock startles the gulls (they swerve and settle again), a landing creaks a crate and it settles,
## nothing has collision, and a boss start shuts it off.
var R: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[inter101-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

## wait (in rendered frames) until `cond` holds, giving up after `secs` of wall time. The effects settle on frame delta
## (real seconds), so a fixed frame count is wrong at both extremes: too short when frames are fast, too long under load.
func _until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000.0: return false
		await get_tree().process_frame
	return true

func _put(p: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.grounded = true; pl.dash_t = 0.0; pl.since_dash = 9.0
	R._near_clock = 0.0
	await _frames(4)

func _land(at: Vector3) -> void:
	var pl = Game.player
	pl.global_position = at + Vector3(0, 2.0, 0); pl.grounded = false; pl.velocity = Vector3(0, -16, 0)
	await _frames(3)
	pl.global_position = at; pl.grounded = true; pl.velocity = Vector3.ZERO
	await _frames(3)

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var s: Dictionary = R.stats
	for i in 600:
		if not R._gulls.is_empty(): break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	print("[inter101-test] ", s)
	_check("found %d flock gulls, %d crates" % [s.flocks, s.crates], s.ready and s.flocks >= 3 and s.crates >= 1)
	_check("no collision under it", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	# gulls: make them visible, dash near, they startle and settle
	for g in R._gulls: (g.n as Node3D).visible = true
	var g: Dictionary = R._gulls[0]
	var gp: Vector3 = (g.n as Node3D).global_position
	await _put(Vector3(gp.x - 15.0, 0.1, gp.z))
	var st0: int = s.startles
	pl.dash_t = 0.1; pl.since_dash = 0.0
	await _frames(3)
	_check("a dash startles the flock (%d)" % (s.startles - st0), s.startles > st0 and g.get("s", 0.0) > 0.0)
	pl.dash_t = 0.0; pl.since_dash = 9.0
	await _until(func(): return not g.has("s") and R._hot.is_empty(), 30.0)
	_check("and it settles back", not g.has("s") and R._hot.is_empty())
	# crates
	var c: Dictionary = R._crates[0]
	var bx: AABB = c.box
	var top := Vector3(bx.get_center().x, bx.end.y + 0.05, bx.get_center().z)
	await _put(top)
	var k0: int = s.creaks
	await _land(top)
	_check("landing on a crate makes it creak (%d)" % (s.creaks - k0), s.creaks > k0)
	await _until(func(): return R._wob.is_empty(), 30.0)
	_check("and it settles back", R._wob.is_empty())
	Game.boss_started.emit("TEST")
	await _frames(2)
	var st1: int = s.startles
	pl.dash_t = 0.1; pl.since_dash = 0.0
	g.erase("s"); R._hot.clear()
	await _put(Vector3(gp.x - 15.0, 0.1, gp.z))
	pl.dash_t = 0.1; pl.since_dash = 0.0
	await _frames(4)
	_check("a boss fight shuts it off", s.startles == st1)
	print("[inter101-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
