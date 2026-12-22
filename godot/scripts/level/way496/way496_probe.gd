extends Node
## way496 probe, headless, on a copy of a finished save (roam495's `--roam495-make`):
##   `--auto-continue --no-cutscenes --no-capture --save=X --way496-probe[=out]`
##     GOAL    nothing of the story is still marked once the level is over: HUD marker, beacons, LOST? card
##     NEAR    round each thing a Ping can lead to, walkable spots within its 30 m pins: is the way there far longer than it looks,
##             and does the Ping then lay a trail
##     FOLLOW  from every area to every City Run pad, side job and find: walk the dots to their end, Ping again, until it is pinned
##     BUSY    a Ping in the middle of a City Run or a side job with finds still out there
##     DOTS    a real Ping under the mast's pad and at the far end of the city
const R := preload("res://scripts/level/roam496/roam496.gd")
const R495 := preload("res://scripts/level/roam495/roam495.gd")
const P := preload("res://scripts/level/ping273/ping273.gd")
const LONG := 60.0
var out := ""
var rows: Array = []
var fails := 0
var t := 0.0
var toasts: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--way496-probe="): out = a.get_slice("=", 1)
	_run.call_deferred()

func _physics_process(dt: float) -> void: t += dt

func _row(s: String) -> void:
	rows.append(s); print("[way496-probe] ", s)

func _check(ok: bool, s: String) -> void:
	if not ok: fails += 1
	_row("%s %s" % ["PASS" if ok else "FAIL", s])

func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

func _go(p: Vector3) -> void:
	Game.player.global_position = p + Vector3(0, 0.1, 0); Game.player.velocity = Vector3.ZERO

func _end() -> void:
	_row("%s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _len(path: PackedInt32Array) -> float:
	var s := 0.0
	for i in range(1, path.size()): s += P.inst._pos(path[i]).distance_to(P.inst._pos(path[i - 1]))
	return s

## metres along the Ping's own route (-1: it finds none)
func _way(from: Vector3, to: Vector3) -> float:
	var a: int = P.inst.node_near(from, 3, 3.0, 2.0)
	var b: int = P.inst.node_near(to, 2, 2.0, 3.0)
	if b < 0: b = P.inst._rail_goal(to)
	if b < 0: b = P.inst.node_near(to, 6, 10.0, 3.0)
	if a < 0 or b < 0: return -1.0
	if a == b: return 0.0
	var r: PackedInt32Array = P.inst._route(a, b, true)
	return -1.0 if r.size() < 2 else _len(r)

## everything a Ping can lead to: { name, pos }
func _targets() -> Array:
	var o: Array = []
	for r in R.replays(): o.append({ name = "run:" + String(r.name), pos = r.pos })
	for it in R495.all(): if it.kind != "job" or it.id == "cams": o.append({ name = it.key, pos = it.pos })
	return o

func _run() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 900000: _check(false, "the pads never came"); _end(); return
	P.inst.bake_now()
	var keep: Dictionary = Game.data.duplicate(true)
	await _goal()
	_near()
	_follow()
	await _busy()
	await _dots()
	Game.data = keep
	_end()

func _goal() -> void:
	var wf: Node = Game.main.get_node("Wayfinding")
	var bad := 0
	for z in ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard"]:
		for zz in Game.story.zones: if zz.id == z: _go(Vector3(zz.rect.get_center().x, float(zz.get("y", 0.0)) + 1.0, zz.rect.get_center().y))
		await _wait(9.0)      # past IDLE_HUD (7 s) standing still
		var lit: int = wf.beacons.filter(func(b): return b.on).size()
		if Game.hud._objective_world() != null or lit > 0 or wf.hud_latch: bad += 1; _row("  %s: marker %s, beacons %d, latch %s" % [z, Game.hud._objective_world(), lit, wf.hud_latch])
	_check(bad == 0, "GOAL no story marker, beacon or lost marker left in any area")

func _near() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 496
	var n := 0; var far := 0; var none := 0; var blind := 0; var over := 0; var flat_ := 0
	var keep_ran: Array = R.inst._ran
	for tg in _targets():
		var tp: Vector3 = tg.pos
		var worst := 0.0; var wf := Vector3.ZERO; var c := 0; var tries := 0
		var tl := 0; var tb := 0
		while c < 14 and tries < 400:
			tries += 1
			var ang := rng.randf() * TAU; var rr := rng.randf_range(8.0, 29.0)
			var a: int = P.inst.node_near(tp + Vector3(cos(ang) * rr, rng.randf_range(-20.0, 12.0), sin(ang) * rr), 1, 1.5, 1.5)
			if a < 0: continue
			var at: Vector3 = P.inst._pos(a)
			if at.distance_to(tp) > 29.0: continue
			c += 1; n += 1
			var w := _way(at, tp)
			if w < 0.0: none += 1; continue
			var trail := _trails(at, tp)
			if w > LONG:
				far += 1; tl += 1
				if not trail:
					tb += 1
					if tp.y - at.y > 6.0: blind += 1
					else: flat_ += 1
			elif trail and w < 35.0: over += 1
			if w > worst: worst = w; wf = at
		if tl > 0: _row("  %-24s %d of %d spots within 30 m are over %d m of walking away (%d without a trail), worst %.0f m from %s" % [tg.name, tl, c, LONG, tb, worst, wf.snapped(Vector3.ONE * 0.5)])
	_row("NEAR %d spots: %d a long way round, %d with no route, %d get dots they hardly need" % [n, far, none, over])
	_row("  pins only, with the goal at about his height or below (left as it was): %d of %d" % [flat_, far])
	_check(blind == 0, "NEAR a goal high overhead always gets a trail: %d of %d get pins only" % [blind, far - flat_])

## would a Ping at `at` with only this left lay dots
func _trails(at: Vector3, tp: Vector3) -> bool:
	if ResourceLoader.exists("res://scripts/level/way496/way496.gd"): return at.distance_to(tp) > 30.0 or load("res://scripts/level/way496/way496.gd").hard(at, tp)
	return at.distance_to(tp) > 30.0

func _follow() -> void:
	var starts := {}
	for z in Game.story.zones:
		if z.id in ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard"]:
			var h := R495P245.new(); starts[z.id] = h._floor_spot(z); h.free()
	var n := 0; var bad := 0; var pings := 0; var longest := 0
	for tg in _targets():
		for s in starts:
			var at: Vector3 = starts[s]; var tp: Vector3 = tg.pos
			n += 1
			var k := 0; var why := ""; var seen := {}
			while at.distance_to(tp) > 30.0 or _trails(at, tp):
				var d = P.dots(at, tp, 10, 2.2, 2.4, true)
				if d == null: why = "no route"; break
				if d.is_empty(): break
				var last: Vector3 = d[d.size() - 1]
				if last.distance_to(at) < 1.0: why = "dots go nowhere"; break
				if seen.has(last.snapped(Vector3.ONE)): why = "goes round in circles"; break
				seen[last.snapped(Vector3.ONE)] = true
				at = last; k += 1
				if k > 60: why = "over 60 Pings"; break
			pings += k; longest = maxi(longest, k)
			if why != "": bad += 1; _row("  %s -> %s: %s at %s, %.0f m short" % [s, tg.name, why, at.snapped(Vector3.ONE * 0.5), at.distance_to(tp)])
	_check(bad == 0, "FOLLOW %d walks along the dots, %d don't get there; %.1f Pings a walk, longest %d" % [n, bad, pings / float(n), longest])
const R495P245 := preload("res://scripts/level/roam245/roam245_probe.gd")

func _ping() -> int:
	var dp: Node = Game.main.get_node("DodgerPing")
	for m in dp.trail: m.visible = false
	dp.trail_t = 0.0; dp.pend = {}; dp.charge = dp.MAX
	dp.try_ping()
	var e := t + 7.0
	while not (dp.pend as Dictionary).is_empty() and t < e: await get_tree().physics_frame
	await _wait(0.3)
	return dp.trail.filter(func(m): return m.visible).size()

func _busy() -> void:
	_go(Vector3(98, 6.2, -38)); await _wait(1.0)      # Pier C
	var n0 := await _ping()
	R.inst.run = { id = "plaza", phase = "go", t = 0.0, next = 0, splits = [] }
	R.inst.set_physics_process(false)
	var n1 := await _ping()
	R.inst.run = {}; R.inst.set_physics_process(true)
	_check(n1 == 0, "BUSY finds left, in the middle of a City Run: %d dots lead elsewhere (outside a run: %d)" % [n1, n0])
	var sj: Node = Game.main.get_node("SideJobs")
	sj.run = { id = "stamps", phase = "go", t = 0.0 }
	sj.set_physics_process(false); sj.set_process(false)
	var n2 := await _ping()
	sj.run = {}; sj.set_physics_process(true); sj.set_process(true)
	_check(n2 == 0, "BUSY in the middle of a side job: %d dots" % n2)

func _dots() -> void:
	for it in R495.left():
		match it.kind:
			"job": Game.main.get_node("SideJobs")._set_record(it.id, { done = true, gold = true })
			"find": Game.data.collected[it.key] = true
			_: Game.collect(it.kind, it.id)
	Game.main.get_node("Collectibles").refresh()
	Game.data[R.KEY] = {}
	for r in R.RUNS: if r.id != "mast": Game.data[R.KEY][r.id] = { best = 20.0, splits = [] }
	await _wait(8.0)
	var mast: Vector3 = R.def("mast").pad
	for c in [["on the ground by the mast", P.inst.node_near(mast + Vector3(4, -20, 6), 14, 6.0, 6.0)], ["on the catwalk level", P.inst.node_near(mast + Vector3(-4, -8, 6), 14, 5.0, 5.0)]]:
		if c[1] < 0: _row("  no floor " + c[0]); continue
		var at: Vector3 = P.inst._pos(c[1])
		_go(at); await _wait(1.0)
		var n := await _ping()
		_check(n > 0, "DOTS %s %s, %.0f m under the Long Line's pad: %d dots" % [c[0], at.snapped(Vector3.ONE * 0.5), mast.y - at.y, n])
