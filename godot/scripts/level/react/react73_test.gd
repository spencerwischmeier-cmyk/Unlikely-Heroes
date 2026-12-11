extends Node
## `--react73-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): react73 places its awnings, chimes,
## bunting and breakables, each reaction fires (awning dips, chime rings, bunting sways, a pot pops and grows back, dust,
## leaves and puddle ripples are made), everything settles and sleeps, there is no collision, and a boss start shuts it off.

var R: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[react73-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _first(kind: String, sub := "") -> Dictionary:
	for it in R.items:
		if it.kind == kind and (sub == "" or it.sub == sub): return it
	return {}

## run Vesk along `dir` through `p` at dash speed
func _run_through(p: Vector3, dir: Vector3, floor_y: float) -> void:
	var pl = Game.player
	pl.global_position = p - dir * 4.0 + Vector3(0, floor_y - p.y + 0.1, 0)
	await _frames(30)
	for i in 30:
		pl.global_position += dir * 0.28
		pl.velocity = dir * 16.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var s: Dictionary = R.stats
	print("[react73-test] ", s)
	_check("placed %d (awning %d, chime %d, bunting %d, breakable %d)" % [s.placed, s.awning, s.chime, s.bunting, s.pot],
		s.ready and s.awning >= 6 and s.chime >= 6 and s.bunting >= 5 and s.pot >= 15)
	_check("no collision under it", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	R.respawn_after = 2.0
	# awning: run under it
	var aw := _first("awning")
	var adir: Vector3 = ((aw.h as Node3D).global_transform.basis * Vector3(0, 0, -1)).normalized()
	var tip: Vector3 = (aw.h as Node3D).global_position + (-adir) * 1.0
	await _run_through(tip, adir, aw.floor_y)
	var dips0: int = s.dips
	_check("an awning dips when Vesk runs under it", s.dips > 0)
	# chime
	var ch := _first("chime", "tube")
	var cdir := Vector3(1, 0, 0)
	var rings0: int = s.rings
	var swung := false
	pl.global_position = (ch.home as Vector3) - cdir * 4.0 + Vector3(0, ch.floor_y - ch.home.y + 0.1, 0)
	await _frames(30)
	for i in 30:
		pl.global_position += cdir * 0.28
		pl.velocity = cdir * 16.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if (ch.D as Vector2).length() > 0.03: swung = true
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	_check("a chime rings and swings when brushed", s.rings > rings0 and swung)
	# bunting: a bolt through it
	var bu := _first("bunting")
	var bn: Vector3 = ((bu.h as Node3D).global_transform.basis * Vector3(0, 0, 1)).normalized()
	pl.global_position = (bu.home as Vector3) + bn * 6.0 + Vector3(0, bu.floor_y - bu.home.y + 0.1, 0)
	await _frames(30)
	var nd := Node3D.new(); Game.combat.add_child(nd); nd.global_position = (bu.home as Vector3) + bn * 3.0
	Game.combat.bolts.append({ node = nd, vel = -bn * 55.0, life = 0.3, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
	var sway := false
	for i in 25:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if absf(bu.D) > 0.03 or absf(bu.W) > 0.1: sway = true
	_check("a shot sets bunting swaying", sway)
	# breakable: dash through, hidden, then back
	var pot := _first("pot")
	var pops0: int = s.pops
	await _run_through(pot.home, Vector3(1, 0, 0), pot.floor_y)
	_check("a pot pops when Vesk dashes through (hidden %s)" % [not (pot.node as Node3D).visible], s.pops > pops0 and not (pot.node as Node3D).visible)
	pl.global_position += Vector3(40, 0, 0)
	var back := false
	for i in 400:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if (pot.node as Node3D).visible and pot.state == 0: back = true; break
	_check("it grows back when Vesk is away", back)
	# dust on scrap floors
	var d0: int = s.dust
	pl.global_position = Vector3(0, 0.1, 135)
	await _frames(20)
	R._last_pos = pl.global_position
	for i in 70:
		pl.global_position += Vector3(0.25, 0, 0)
		pl.velocity = Vector3(15, 0, 0); pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("dust kicks up on the junkyard floor (%d)" % (s.dust - d0), s.dust > d0)
	# leaves in the gardens
	var l0: int = s.leaf
	var gp := Vector3(-60, 8.9, -5)
	pl.global_position = gp
	await _frames(20)
	R._last_pos = pl.global_position
	for i in 70:
		pl.global_position += Vector3(0.2, 0, 0)
		pl.velocity = Vector3(12, 0, 0); pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("leaves scatter in the Roof Gardens (%d)" % (s.leaf - l0), s.leaf > l0)
	# ripples in a puddle
	R._find_puddles()
	var pud: Dictionary = {}
	for p in R.puddles: pud = p; break
	if pud.is_empty(): _check("a puddle to ripple", false)
	else:
		var r0: int = s.ripple
		pl.global_position = (pud.home as Vector3) + Vector3(-3, 0.1, 0)
		await _frames(20)
		R._last_pos = pl.global_position
		for i in 40:
			pl.global_position += Vector3(0.18, 0, 0)
			pl.velocity = Vector3(10, 0, 0); pl.grounded = true
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		_check("a puddle ripples under his feet (%d)" % (s.ripple - r0), s.ripple > r0)
	# everything settles
	pl.velocity = Vector3.ZERO
	var settled := false
	for i in 900:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if R.active.is_empty(): settled = true; break
	_check("everything settles and sleeps (active %d)" % R.active.size(), settled)
	Game.boss_started.emit("TEST")
	await _frames(2)
	_check("a boss fight shuts it off", not R.visible)
	print("[react73-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
