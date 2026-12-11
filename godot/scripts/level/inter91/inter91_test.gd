extends Node
## `--inter91-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): inter91 finds its waters, trees, hanging
## things and machines; wading splashes, running under / landing by / shooting a tree sheds leaves, a dash and a landing widen the
## swing of hanging things and then settle, a landing or a shot makes a generator shudder and spark; it is idle when Vesk is far, has no
## collision, and a boss start shuts it off.

var R: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[inter91-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

## put Vesk at `p` and let the near lists refresh
func _put(p: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.grounded = true; pl.dash_t = 0.0; pl.since_dash = 9.0
	R._near_clock = 0.0
	await _frames(4)

func _dash(from: Vector3, dir: Vector3, n := 24) -> void:
	var pl = Game.player
	pl.global_position = from
	for i in n:
		pl.global_position += dir * 0.25
		pl.velocity = dir * 15.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	pl.dash_t = 0.0; pl.since_dash = 9.0; pl.velocity = Vector3.ZERO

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
	print("[inter91-test] ", s)
	_check("found %d waters, %d trees, %d hanging things, %d machines" % [s.waters, s.trees, s.hosts, s.machines],
		s.ready and s.waters >= 2 and s.trees >= 3 and s.hosts >= 1 and s.machines >= 1)
	_check("no collision under it", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	# far away: nothing near, nothing runs
	await _put(Vector3(0, 0.1, 400))
	_check("idle when Vesk is far", R._near_w.is_empty() and R._near_t.is_empty() and R._near_h.is_empty() and R._near_m.is_empty())
	# wading
	var w: Dictionary = R._waters[0]
	for cand in R._waters: if cand.round: w = cand
	var c: Vector3 = w.c
	await _put(c + Vector3(-1.0, 0.1, 0.0))
	var sp0: int = s.splashes
	await _dash(c + Vector3(-1.0, 0.1, 0.0), Vector3(1, 0, 0), 8)
	_check("wading throws splashes (%d)" % (s.splashes - sp0), s.splashes > sp0)
	var sp1: int = s.splashes
	await _land(c + Vector3(0.0, 0.1, 0.0))
	_check("landing in the water splashes (%d)" % (s.splashes - sp1), s.splashes > sp1)
	_check("ripples and spray come from small pools (%d rings, %d spray)" % [R._ring_pool.size(), R._pool_spray.size()],
		R._ring_pool.size() >= 1 and R._ring_pool.size() <= 4 and R._pool_spray.size() >= 1 and R._pool_spray.size() <= 4)
	# trees
	var t: Dictionary = R._trees[0]
	var base: Vector3 = t.base
	var tc: Vector3 = t.crown
	t.cd = 0.0
	var lv0: int = s.leaves
	await _put(Vector3(tc.x - 4.0, base.y + 0.1, tc.z))
	await _dash(Vector3(tc.x - 4.0, base.y + 0.1, tc.z), Vector3(1, 0, 0), 24)
	_check("running under a tree sheds leaves (%d)" % (s.leaves - lv0), s.leaves > lv0)
	t.cd = 0.0
	var lv1: int = s.leaves
	R._shot(tc + Vector3(0.2, 0.1, 0.0))
	_check("a shot into the crown sheds leaves", s.leaves > lv1)
	t.cd = 0.0
	var lv2: int = s.leaves
	await _put(Vector3(tc.x + t.r + 1.5, base.y + 0.1, tc.z))
	await _land(Vector3(tc.x + t.r + 1.5, base.y + 0.1, tc.z))
	_check("a hard landing beside a tree sheds leaves", s.leaves > lv2)
	# hanging things
	var sw: Dictionary = R._sw[0]
	var at: Vector3 = (sw.node as Node3D).global_position
	await _put(at + Vector3(-3.0, -1.5, 0.0))
	var k0: int = s.kicks
	await _dash(at + Vector3(-3.0, -1.5, 0.0), Vector3(1, 0, 0), 12)
	_check("hanging things swing wider when Vesk dashes past (%d)" % (s.kicks - k0), s.kicks > k0 and sw.get("g", 0.0) > 0.0)
	R._decay_kicks(20.0)
	_check("and settle back (g %s)" % [sw.get("g", 0.0)], not sw.has("g") and R._kicked.is_empty())
	# machines
	var m: Dictionary = R._machines[0]
	var mp: Vector3 = m.pos
	await _put(mp + Vector3(-2.0, -0.8, 0.0))
	var sh0: int = s.shudders
	await _land(mp + Vector3(-2.0, -0.8, 0.0))
	_check("a landing beside a generator makes it shudder (%d)" % (s.shudders - sh0), s.shudders > sh0)
	m.cd = 0.0
	var sh1: int = s.shudders
	R._shot(mp + Vector3(0.5, 0, 0))
	_check("a shot dings it", s.shudders > sh1)
	await _frames(40)
	_check("and it settles back in place", (m.node as Node3D).position == (m.home as Vector3) and R._shake.is_empty())
	# a boss fight shuts it off
	Game.boss_started.emit("TEST")
	await _frames(2)
	var lv3: int = s.leaves
	t.cd = 0.0
	R._shot(tc)
	await _dash(Vector3(tc.x - 4.0, base.y + 0.1, tc.z), Vector3(1, 0, 0), 16)
	_check("a boss fight shuts it off", s.leaves == lv3)
	print("[inter91-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
