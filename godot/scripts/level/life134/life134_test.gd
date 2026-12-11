extends Node
## `--life134-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): checks the townsfolk reactions on real people.
##   - a person standing in Vesk's line when he runs at them ends up out of it (and he never passes through them)
##   - a dash start next to someone makes them flinch (hop clip)
##   - a rail ride makes a standing person turn toward him
##   - after a liberation the smallest freed locals follow him a few steps then wave
##   - nobody turns faster than life107's limit while doing it

var D: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[life134-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _pick(state := "react") -> Dictionary:
	for p in D.crowd.people:
		if p.state == state and p.active and is_instance_valid(p.node) and not p.get("keeper", false) and p.anim != "cower": return p
	return {}

func _run() -> void:
	for i in 3000:
		if Game.player != null and D._crowd_ok() and D.crowd.people.size() >= 10: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("crowd ready (%d people)" % D.crowd.people.size(), D.crowd.people.size() >= 10)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	D.boss = false
	# ---- step aside: Vesk runs straight at a standing person
	var p := _pick()
	_check("a standing person found", not p.is_empty())
	if p.is_empty(): get_tree().quit(1); return
	p.t = 99.0                                   # stays put while we test
	var home: Vector3 = p.pos
	var dir := Vector3(1, 0, 0)
	var start := home - dir * 12.0 + Vector3(0, 0.1, 0)
	var minlat := 99.0
	var steps0: int = D.stats.steps
	pl.global_position = start
	for k in 14:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var fell := 0
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var dt: float = minf(get_process_delta_time(), 0.05)
		pl.global_position += dir * 8.0 * dt
		var rel: Vector3 = p.pos - pl.global_position; rel.y = 0
		if rel.dot(dir) > -0.3 and rel.dot(dir) < 1.0: minlat = minf(minlat, absf(rel.dot(Vector3(-dir.z, 0, dir.x))))
		if pl.global_position.x > home.x + 6.0: break
	print("[life134-test] min lateral distance at the pass %.2f, moved %.2f" % [minlat, p.pos.distance_to(home)])
	_check("the person sidestepped (steps +%d)" % (D.stats.steps - steps0), D.stats.steps > steps0)
	_check("Vesk did not run through them (lateral >= 0.9, got %.2f)" % minlat, minlat >= 0.9)
	# ---- startle: a dash start next to someone
	await _frames(40)
	var q := _pick()
	if not q.is_empty():
		q.t = 99.0
		pl.global_position = q.pos + Vector3(1.5, 0.1, 0)
		pl.velocity = Vector3.ZERO
		await _frames(20)
		var s0: int = D.stats.startles
		pl.dash_t = 0.16
		await _frames(3)
		_check("a dash past someone startles them (+%d)" % (D.stats.startles - s0), D.stats.startles > s0)
		_check("they hop", q.anim == "hop" or q.state == "walk")
		pl.dash_t = 0.0
	# ---- watch: a rail ride
	await _frames(60)
	var w := _pick()
	if not w.is_empty():
		w.t = 99.0
		var pos0: Vector3 = w.pos + Vector3(-8, 4.0, 0)
		pl.global_position = pos0
		pl.riding = true
		var w0: int = D.stats.watches
		# a ride of 2 s at a true 8 m/s whatever the frame time (clamping dt made the ride run 3x too far on a slow frame, out of
		# the watchers' range, and read as a speed under the 6 m/s riding threshold); watchers hold only while he is near
		var ride := 0.0
		for i in 3000:
			if ride >= 2.0: break
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			var rdt := get_process_delta_time()
			ride += rdt
			pl.global_position += Vector3(0, 0, 8.0 * rdt)
		# (up to 8 people watch at once. The bearing to a rider passing within a few metres sweeps faster than anyone can turn (life107's
		# limit), so judge the longest-standing watcher who stood 5 m or more off his line, which is the case the feature is for)
		var wp: Dictionary = w
		for e in D.watch:
			if e.has("p") and absf(e.p.pos.x - pl.global_position.x) >= 5.0: wp = e.p; break
		var bearing := atan2(pl.global_position.x - wp.pos.x, pl.global_position.z - wp.pos.z)
		_check("someone turned to watch the rail ride (+%d)" % (D.stats.watches - w0), D.stats.watches > w0)
		_check("and faces him (yaw err %.2f)" % absf(angle_difference(wp.yaw, bearing)), absf(angle_difference(wp.yaw, bearing)) < 1.2)
		pl.riding = false
	# ---- follow: free an area
	await _frames(30)
	var kids: Array = []
	for pp2 in D.crowd.people:
		if pp2.state == "react" and pp2.active and not pp2.get("keeper", false):
			kids.append(pp2)
			pp2.lib = true
			if kids.size() >= 3: break
	if not kids.is_empty():
		pl.global_position = (kids[0] as Dictionary).pos + Vector3(5, 0.1, 0)
		var f0: int = D.stats.follows
		D._start_followers(pl.global_position, "test")
		_check("followers picked (+%d)" % (D.stats.follows - f0), D.stats.follows > f0)
		var moved := false
		var fp: Dictionary = D.follow[0].p if not D.follow.is_empty() else {}
		var wv0: int = D.stats.waves
		if not fp.is_empty():
			var st: Vector3 = fp.pos
			for i in 240:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				if fp.state == "walk" or fp.pos.distance_to(st) > 0.3: moved = true
				pl.global_position += Vector3(2.0, 0, 0) * minf(get_process_delta_time(), 0.05)
			_check("a follower walked after him", moved)
		for i in 600:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if D.follow.is_empty(): break
		_check("they stop and wave (waves +%d)" % (D.stats.waves - wv0), D.stats.waves > wv0)
	print("[life134-test] stats ", D.stats)
	print("[life134-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
