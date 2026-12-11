extends Node
## `--event78-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): every world moment is
## placed, can only be hit on the shot layer (nothing solid), and pays off when triggered the way Vesk would.

var E: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[event78-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _run() -> void:
	for i in 600:
		if E.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check("placed %d moments (%d skipped)" % [E.stats.placed, E.stats.skipped], E.stats.placed == 7 and E.stats.ready)
	var solid := 0
	for c in E.find_children("*", "CollisionObject3D", true, false):
		if (c as CollisionObject3D).collision_layer & 1 != 0: solid += 1
	_check("nothing solid (%d bodies on the floor layer)" % solid, solid == 0)
	for id in E.M: Game.data.collected.erase("%s:event78:%s" % [Game.data.level, id])
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	var nuts0: int = Game.nuts()
	var M: Dictionary = E.M
	for id in ["fruit", "valve", "bell", "lamps", "lift", "kite", "pinwheel"]:
		if not M.has(id):
			_check("moment %s was placed" % id, false)
			print("[event78-test] %d FAILED" % _fails)
			get_tree().quit(1)
			return
	# shots / wrench: through the real target protocol
	for id in ["fruit", "valve", "bell", "lamps", "kite"]:
		var m: Dictionary = M[id]
		var h: Node3D = m.hit
		pl.global_position = (m.pos as Vector3) + Vector3(0, 0.1, 8)
		_check("%s: target is in targets + crate, layer 4 only" % id, h.is_in_group("targets") and h.is_in_group("crate") and (h as CollisionObject3D).collision_layer == 4)
		_check("%s: damage() answers" % id, h.damage(1.0, h.global_position, Vector3.FORWARD))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.6): return
	_check("fruit: net dropped, fruit scattered", (M.fruit.load as Node3D).position.y < -1.5 and E.get_child_count() >= 8)
	_check("valve: jet on", (M.valve.jet as CPUParticles3D).emitting and (M.valve.pool as Node3D).visible)
	_check("bell: tug answers", (M.bell.tug as Node3D).visible)
	_check("kite: freed and aloft", (M.kite.kite as Node3D).global_position.y > (M.kite.pos as Vector3).y + 3.5)
	# the lamp cascade runs on frame time: poll (up to 15 s wall) so a loaded box does not fail it
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not (M.lamps.lit == (M.lamps.lamps as Array).size() and M.lamps.lit >= 4):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if Time.get_ticks_msec() - t0 < 3500:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.5 - (Time.get_ticks_msec() - t0) / 1000.0): return
	_check("lamps: all %d lit" % (M.lamps.lamps as Array).size(), M.lamps.lit == (M.lamps.lamps as Array).size() and M.lamps.lit >= 4)
	# slam beside the hoist
	var lf: Dictionary = M.lift
	pl.global_position = (lf.pos as Vector3) + Vector3(0, 0.1, 4.5)
	await _frames(40)
	pl.grounded = false; pl.slam = 2
	await _frames(2)
	pl.slam = 0; pl.grounded = true
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.5): return
	_check("lift: unjammed, the worker rides up", (lf.car as Node3D).position.y > 3.0 and (lf.worker as Node3D).visible and absf((lf.car as Node3D).rotation.z) < 0.01)
	# a dash past the pinwheels
	var pw: Dictionary = M.pinwheel
	pl.global_position = (pw.pos as Vector3) + Vector3(-5, 0.1, 1.5)
	await _frames(40)
	var dir := Vector3(1, 0, 0)
	for i in 30:
		pl.global_position += dir * 0.2
		pl.velocity = dir * 16.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if pw.spin_t > 0.0: break
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	var w0: float = (pw.rotors[0].n as Node3D).rotation.z
	await _frames(10)
	_check("pinwheel: spins up after a dash", pw.fired and absf((pw.rotors[0].n as Node3D).rotation.z - w0) > 0.3)
	await _frames(30)
	var tips := 0
	for id in M: if Game.data.collected.get("%s:event78:%s" % [Game.data.level, id], false): tips += 1
	_check("every moment paid its one tip (%d of 7, sprockets %+d)" % [tips, Game.nuts() - nuts0], tips == 7)
	# a second trigger pays nothing more
	var before: int = E.stats.get("paid", 0)
	(M.bell.hit as Node3D).set("dead", false)
	M.bell.cd = 0.0
	(M.bell.hit as Node3D).call("damage", 1.0, Vector3.ZERO, Vector3.FORWARD)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.5): return
	_check("tips are once only", E.stats.get("paid", 0) == before)
	print("[event78-test] %s" % ("ALL PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
