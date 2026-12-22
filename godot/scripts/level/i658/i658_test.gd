extends Node
## `--i658-test` (headless, --no-title --no-bots --no-cutscenes --no-capture): every open water draws its own rings when Vesk runs, lands
## or stands in it, puddles throw drops, dry ground gives nothing, and he still stands on the pond.
const X := preload("res://scripts/level/i658/i658.gd")
const W := preload("res://scripts/level/water351/water351.gd")
const I91 := preload("res://scripts/level/inter91/inter91.gd")
var _fails := 0

func _check(n: String, ok: bool) -> void:
	print("[i658-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _ready() -> void: _run.call_deferred()

func _wait(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _hoops() -> int:
	return I91.inst._ring_pool.filter(func(r): return r.on).size()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000 and (X.inst == null or X.inst.mats.is_empty() or Game.player == null): await get_tree().process_frame
	var x = X.inst
	_check("ready", x != null and not x.mats.is_empty())
	if x == null: get_tree().quit(1); return
	var pl = Game.player
	Game.input_locked = true
	pl.set_physics_process(false)
	var st: Dictionary = x.stats
	for s in W.spots.filter(func(q): return q.src in ["gardens", "fountain"]):
		var c: Vector3 = s.c
		var ax: Vector3 = (W.at(s, 1.0, 0.0) if s.hx > s.hz else W.at(s, 0.0, 1.0)) - c
		var mid := c + (ax.normalized() * 2.2 if s.src == "fountain" else Vector3.ZERO)      # (its middle is the column)
		var name_ := "%s (%.0f, %.1f, %.0f)" % [s.src, c.x, c.y, c.z]
		pl.global_position = mid - Vector3(0, 0.15, 0); pl.grounded = true; pl.velocity = Vector3.ZERO; pl.dash_t = 0.0
		await _wait(40)
		var a: int = st.rings
		for i in 75:
			pl.velocity = ax.normalized() * 7.0; pl.grounded = true
			await _wait(1)
		var run: int = int(st.rings) - a
		var b: int = st.big
		pl.grounded = false; pl.velocity = Vector3(0, -13, 0); await _wait(24)
		pl.grounded = true; pl.velocity = Vector3.ZERO; await _wait(24)
		_check("%s: running makes rings in the water (%d), landing splashes (%d), no hoops (%d)" % [name_, run, int(st.big) - b, _hoops()], run >= 2 and int(st.big) > b and _hoops() == 0)
		var c0: int = st.idle
		await _wait(200)
		_check("%s: standing still leaves faint rings (%d)" % [name_, int(st.idle) - c0], int(st.idle) > c0)
	for src in ["look64", "react", "row52"]:
		var ps: Array = W.spots.filter(func(q): return q.src == src and q.kind == "puddle" and q.hx > 0.7)
		if ps.is_empty(): continue
		var s: Dictionary = ps[0]
		var ax: Vector3 = W.at(s, 1.0, 0.0) - (s.c as Vector3)
		pl.global_position = (s.c as Vector3) - ax * 3.0; pl.velocity = Vector3.ZERO; await _wait(30)
		var a: int = st.small + st.big
		for i in 30:
			pl.global_position = (s.c as Vector3) - Vector3(0, 0.012, 0) + ax * (-1.0 + i * 0.066); pl.velocity = ax.normalized() * 8.0; pl.grounded = true
			await _wait(1)
		_check("%s puddle: running through it throws drops (%d)" % [src, int(st.small) + int(st.big) - a], int(st.small) + int(st.big) > a)
	pl.velocity = Vector3.ZERO; pl.global_position = Vector3(0, 0.05, 40); await _wait(90)
	var sum: int = st.rings + st.idle + st.small + st.big
	for i in 40: pl.velocity = Vector3(6, 0, 0); pl.grounded = true; await _wait(1)
	pl.velocity = Vector3.ZERO; await _wait(130)
	_check("dry floor gives nothing", int(st.rings) + int(st.idle) + int(st.small) + int(st.big) == sum)
	# the pond: dropped on it, he stands on top of it as before
	var pond: Dictionary = W.spots.filter(func(q): return q.src == "gardens" and q.round)[0]
	pl.velocity = Vector3.ZERO; pl.global_position = (pond.c as Vector3) + Vector3(1.3, 1.0, 0); pl.grounded = false; pl.set_physics_process(true)
	await _wait(90)
	_check("Vesk stands on the pond (feet %.2f m over the water)" % (pl.global_position.y - (pond.c as Vector3).y), absf(pl.global_position.y - (pond.c as Vector3).y) < 0.12 and pl.grounded)
	print("[i658-test] ", st, " ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
