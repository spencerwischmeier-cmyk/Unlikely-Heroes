extends Node
## atmos501 (2026-12-22, environment and atmosphere round 13): the far districts' lights go out in the panic and come back
## as the city recovers. What existed (checked first): nothing dimmed a far light in the panic. lights226 only animates
## lamps and glowing materials within 70 m of the lens and leaves SkyWorld alone; the panic (panic.gd, traffic.gd) and
## liberation only touch the islands; atmos496's district windows toggle on their own clocks and atmos497 lights more of
## them after the boss. So the outages are new, and so is the way back:
##   - when the panic begins (the Panic node shows: after the intro), power fails across the districts: a seeded share
##     of atmos496's district windows goes dark (15-45 % a district, each window at its own moment over the first 8 s),
##     a few more flicker (irregular dips, at atmos496's 4 Hz), and some districts' underglow lamps (docks/sky.gd's cyan
##     orb under each disk, now on its own copy of the material) go dim or stutter;
##   - after the boss the districts come back one by one in waves along atmos497's recovery k: each district's turn
##     comes at its own seeded k (0.08-0.8); a wave sweeps across it (each window 0-5 s behind, along a seeded
##     direction, easing on over 0.8 s), its flickering stops and its underglow warms back up with a short stutter.
##   - a Continue on a finished save (or any free roam reached without a live defeat) shows the end state at once.
## Before the panic begins nothing differs from main. Emission and instance colours only: no lights, no grade / glow /
## exposure / tonemap changes. Reduced flashing (Game.calm()): no flicker or stutter (flickering windows are held dark).
## PC only (atmos496 builds nothing on phones, and neither does this). Seeded (501xxx).
## `--no-atmos501` = off; `--atmos501-log` = census; (dev) `--atmos501-k=<0..1>` holds the recovery there (stills).
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const R245 := preload("res://scripts/level/roam245/roam245.gd")
const O623 := preload("res://scripts/level/o623/o623.gd")
const RAMP := 240.0                 # without atmos497: its ramp, from the moment the level is done

var L
var log_on := OS.get_cmdline_user_args().has("--atmos501-log")
var stats := { districts = 0, windows = 0, dark = 0, flicker = 0, orbs = 0, back = 0, mode = "" }
var _a496: Node
var _a497n: Node
var _rng := RandomNumberGenerator.new()
var _d: Array = []                  # districts: { c, thr, back 0..1 (k reached), sweep: Vector3, orb: MeshInstance3D, mat, base, orb_kind }
var _w: Array = []                  # affected windows: { i, d, kind (1 dark, 2 flicker), at: s after the panic began, delay: s after its wave, out: 0..1 }
var _state := ""                    # "" before the panic, "out" panic, "back" recovering, "end"
var _t_panic := 0.0
var _t := 0.0
var _tick := 0.0
var _done_t := -1.0                 # (no atmos497) when the level was first seen done
var _force := -1.0
var _log_t := 0.0
var _out := PackedFloat32Array()
var _settle := true                 # one more look at every window once they should all be out
var _flick: Array = []              # the flickering windows of _w (o623: with the power out for good only these change)

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos501") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 235
	set_process(false)
	_rng.seed = 501000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--atmos501-k="): _force = clampf(float(a.get_slice("=", 1)), 0.0, 1.0)
	_build.call_deferred()

func _build() -> void:
	for i in 20:                     # after atmos496 has built its windows
		if not await F.frame(self, true): return
	_a496 = L.get_node_or_null("Atmos496") if L else null
	if _a496 == null or (_a496.get("_win") as Array).is_empty():
		if log_on: print("[atmos501] no atmos496 windows: nothing to do")
		return
	var sw: Node3D = _a496.get("_sw")
	var cs: Array = _a496.get("_districts")
	var at: PackedVector3Array = _a496.get("win_at")
	var rng := RandomNumberGenerator.new(); rng.seed = 501001
	# the districts' turns on the way back, spread over the recovery in a seeded order; how hard each was hit
	var order := range(cs.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1); var tmp = order[i]; order[i] = order[j]; order[j] = tmp
	for i in cs.size():
		var a := rng.randf() * TAU
		_d.append({ c = cs[i], thr = 0.0, back = 0.0, sweep = Vector3(cos(a), 0, sin(a)), hit = rng.randf_range(0.15, 0.45),
			orb = null, mat = null, base = 0.0, orb_kind = 0, wave_t = -1.0 })
	for r in order.size():
		_d[order[r]].thr = lerpf(0.08, 0.8, float(r) / maxf(1.0, order.size() - 1.0))
	# each window: its district (the nearest deck), dark or flickering by the district's hit
	var per := {}
	for i in at.size():
		var p: Vector3 = at[i]
		var best := 0; var bd := INF
		for di in cs.size():
			var dd := Vector2(p.x - (cs[di] as Vector3).x, p.z - (cs[di] as Vector3).z).length()
			if dd < bd: bd = dd; best = di
		var dc: Dictionary = _d[best]
		var roll := rng.randf()
		var kind := 0
		if roll < float(dc.hit): kind = 1
		elif roll < float(dc.hit) + 0.06: kind = 2
		if kind == 0: continue
		var rel := p - (dc.c as Vector3)
		var along := (dc.sweep as Vector3).dot(rel)
		_w.append({ i = i, d = best, kind = kind, at = rng.randf_range(0.0, 8.0), along = along, delay = 0.0, out = 0.0, ph = rng.randf() * 100.0 })
		if kind == 1: stats.dark += 1
		else: stats.flicker += 1; _flick.append(_w[-1])
		per[best] = true
	# the wave: each window 0-5 s behind the district's first, along its sweep
	for di in _d.size():
		var lo := INF; var hi := -INF
		for w in _w: if int(w.d) == di: lo = minf(lo, float(w.along)); hi = maxf(hi, float(w.along))
		for w in _w: if int(w.d) == di: w.delay = 5.0 * (float(w.along) - lo) / maxf(1.0, hi - lo)
	# the underglow lamps: docks/sky.gd's cyan orb under each disk (one shared material: each gets its own copy)
	if sw:
		for c in sw.get_children():
			if not (c is MeshInstance3D) or not ((c as MeshInstance3D).mesh is SphereMesh): continue
			var m = (c as MeshInstance3D).material_override
			if not (m is StandardMaterial3D) or not (m as StandardMaterial3D).emission_enabled: continue
			var em: Color = (m as StandardMaterial3D).emission
			if not (em.b > 0.9 and em.r < 0.4): continue                  # the cyan underglow, not the red rim beacons
			var p: Vector3 = (c as Node3D).position
			for dc in _d:
				if Vector2(p.x - (dc.c as Vector3).x, p.z - (dc.c as Vector3).z).length() < 2.0 and dc.orb == null:
					var mm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					(c as MeshInstance3D).material_override = mm
					dc.orb = c; dc.mat = mm; dc.base = mm.emission_energy_multiplier
					var r := rng.randf()
					dc.orb_kind = 1 if r < 0.35 else (2 if r < 0.5 else 0)     # dim / stutter / steady
					if dc.orb_kind > 0: stats.orbs += 1
					break
	stats.districts = _d.size(); stats.windows = at.size()
	_out.resize(at.size()); _out.fill(0.0)
	if log_on: print("[atmos501] built ", stats)
	set_process(true)

## (dev) atmos495_shots.gd's pair: false shows the districts as on main (no outages), true as they are now
var shown := true
func set_shown(v: bool) -> void:
	shown = v
	if not is_instance_valid(_a496) or _out.is_empty(): return
	var z := PackedFloat32Array(); z.resize(_out.size()); z.fill(0.0)
	_a496.set("outage", _out if v else z)
	_a496.set("outage_dirty", true)
	for dc in _d:
		if dc.mat and not v: (dc.mat as StandardMaterial3D).emission_energy_multiplier = float(dc.base)

func _a497() -> Node:
	if _a497n == null or not is_instance_valid(_a497n): _a497n = L.get_node_or_null("Atmos497") if L else null
	return _a497n

## the recovery: atmos497's k; without it, own ramp from when the level is first seen done (1 at once on a Continue)
func _k(done: bool) -> float:
	if _force >= 0.0: return _force
	var n := _a497()
	if n: return clampf(float(n.get("k")), 0.0, 1.0)
	if not done: return 0.0
	if _done_t < 0.0: _done_t = _t if _t > 20.0 else -1e9
	return smoothstep(0.0, RAMP, _t - _done_t)

func _end() -> void:
	_state = "end"
	for w in _w: w.out = 0.0
	for dc in _d:
		dc.back = 1.0
		if dc.mat: (dc.mat as StandardMaterial3D).emission_energy_multiplier = float(dc.base)
	_push()
	if log_on: print("[atmos501] the city is lit again (end state)")

func _push() -> void:
	for w in _w: _out[int(w.i)] = float(w.out)
	_a496.set("outage", _out)
	_a496.set("outage_dirty", true)

func _process(dt: float) -> void:
	_t += dt
	if _state == "end" or not is_instance_valid(_a496): return
	if O623.ON and _state != "" and _tick - dt > 0.0: _tick -= dt; return     # (o623: nothing below changes a light between two ticks)
	var done := R245.level_done()
	var pn: Node = L.get_node_or_null("Panic") if L else null
	if _state == "":
		# a free city already (a Continue on a finished save): never go out
		if (done and _force < 0.0) or _force >= 1.0: _end(); return
		if pn == null or not (pn as Node3D).visible: return            # the panic has not begun: as main
		_state = "out"; _t_panic = _t
		if preload("res://scripts/level/f757/f757.gd").resumed():      # f757: a Continue: the power failed long ago
			_t_panic = _t - 60.0; _tick = 0.0
			for w in _w: w.out = 1.0
		if log_on: print("[atmos501] the panic begins: power fails across the districts")
	var k := _k(done)
	if _force < 0.0 and done and _state == "out":
		var n := _a497()
		if n and String(n.get("_mode")) == "snap": _end(); return   # atmos497 snapped (a Continue): at once
		_state = "back"
	elif _force >= 0.0 and k > 0.0:
		_state = "back"
	_tick -= dt
	if _tick > 0.0: return
	var step := 0.25 - _tick; _tick = 0.25
	var calm := Game.calm()
	var since := _t - _t_panic
	var back := 0
	for dc in _d:
		if _state == "back" and k >= float(dc.thr) and float(dc.wave_t) < 0.0: dc.wave_t = _t
		if float(dc.wave_t) >= 0.0: back += 1
	stats.back = back
	var o6 = _a496.get("_o6") if O623.ON and shown else null
	# o623: 10 s in, every window that fails is out (the last goes at 8 s + 0.6), so only the flickering ones still change
	for w in (_flick if o6 != null and _state == "out" and since > 10.0 and not _settle else _w):
		var dc: Dictionary = _d[int(w.d)]
		var goal := 0.0
		if float(dc.wave_t) >= 0.0:
			goal = 0.0 if _t - float(dc.wave_t) >= float(w.delay) else 1.0
		else:
			goal = 1.0 if since >= float(w.at) else 0.0
		var o := move_toward(float(w.out), goal, step / 0.8) if goal < float(w.out) else move_toward(float(w.out), goal, step / 0.6)
		w.out = o
		if int(w.kind) == 2 and goal > 0.0 and o >= 1.0:
			# a flickering one: on, with irregular dips out (reduced flashing: held out)
			var f := 1.0 if calm else (1.0 if sin(_t * 7.3 + float(w.ph)) * sin(_t * 2.9 + float(w.ph) * 1.7) > 0.35 else 0.15)
			if o6 != null and not is_equal_approx(_out[int(w.i)], f): o6.touch(int(w.i))
			_out[int(w.i)] = f
			continue
		var v := o * (1.0 if int(w.kind) == 1 else 0.15)
		if o6 != null and not is_equal_approx(_out[int(w.i)], v): o6.touch(int(w.i))
		_out[int(w.i)] = v          # a flickering window between dips stays mostly lit
	if since > 10.0: _settle = false
	if not shown: return
	_a496.set("outage", _out)
	if o6 == null: _a496.set("outage_dirty", true)
	# the underglow
	for dc in _d:
		if dc.mat == null or int(dc.orb_kind) == 0: continue
		var m: StandardMaterial3D = dc.mat
		var base: float = dc.base
		var e := base
		if float(dc.wave_t) >= 0.0:
			var a := _t - float(dc.wave_t)
			e = base * (0.15 + 0.85 * smoothstep(0.0, 3.0, a))
			if not calm and a > 0.6 and a < 1.4: e *= 0.4                    # a stutter as it warms up
		elif since >= 2.0:
			if int(dc.orb_kind) == 1: e = base * 0.15
			else: e = base * (0.15 if (not calm and sin(_t * 5.1 + float(dc.thr) * 40.0) > 0.55) else (0.15 if calm else 0.8))
		m.emission_energy_multiplier = e
	# all districts back and their waves through: done
	if _state == "back" and back == _d.size():
		var settled := true
		for w in _w: if float(w.out) > 0.0: settled = false; break
		for dc in _d: if _t - float(dc.wave_t) < 3.0: settled = false
		if settled: _end()
	stats.mode = _state
	_log_t -= 0.25
	if log_on and _log_t <= 0.0:
		_log_t = 10.0
		var out_n := 0
		for w in _w: if float(w.out) > 0.5: out_n += 1
		print("[atmos501] ", stats, " k %.2f out %d" % [k, out_n])
