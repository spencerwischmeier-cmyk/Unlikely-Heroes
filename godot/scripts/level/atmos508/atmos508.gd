extends Node
## atmos508 (2026-12-22, environment and atmosphere round 14): the far tower ring goes dark with atmos501's districts.
## The ring (docks/sky.gd _towers: 150 towers, 190-810 m out) draws its windows in skyline_look's shader, where one
## `dusk` uniform drives them all, so atmos501 had to leave it lit through the panic. Now each tower has its own value:
## skyline_look reads INSTANCE_CUSTOM.r (`per_tower`, off by default) as the share of that tower's windows that are out.
## The two MultiMeshes the shafts and setbacks are drawn with get custom data in place (same nodes, same draws).
##   - each tower belongs to the atmos501 district nearest it round the ring (by bearing), and is hit like it: a
##     seeded share of its windows (0.08-0.85 of the district's hit, ~1 in 7 towers nearly all) goes out when the panic
##     begins, each tower at its own moment over the first 9 s, its windows winking out over 2.5 s;
##   - when atmos501 brings its district back (atmos497's k), the tower's windows come back 0-6 s behind the district's
##     wave along the same sweep, over 1.5 s; a Continue (atmos501's end state at once) shows the ring lit at once.
## Emission only (the lit windows); aircraft lights are left alone (atmos509: the billboards flicker and dim with them; `--no-atmos509` = off). No lights, no new draws, no grade /
## glow / exposure / tonemap changes. Nothing flickers. PC only, seeded (508xxx).
## `--no-atmos508` = off (the shader's per_tower stays false: as main); `--atmos508-log` = census.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const A768 := preload("res://scripts/level/a768/a768.gd")
const RING_C := Vector2(0, -10)     # sky.gd places the ring round (0, -10) in SkyWorld's frame

var L
var log_on := OS.get_cmdline_user_args().has("--atmos508-log")
var stats := { towers = 0, instances = 0, hit = 0, blackout = 0, out = 0, back = 0 }
var _a501: Node
var _mms: Array = []                # the shafts' and setbacks' MultiMeshes
var _mis: Array = []
var _begun := false                 # the panic's first tick is past
var _mat: ShaderMaterial
var _tw: Array = []                 # towers: { d, goal, at, delay, v, inst: [[mm index, instance], ...] }
var _tick := 0.0
var _still := false                 # a768: reduced flashing, as last told to the shader
var _log_t := 0.0
var shown := true

static func bb_on() -> bool:       # atmos509: the billboards follow the windows
	return on() and not OS.get_cmdline_user_args().has("--no-atmos509")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos508") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 236            # after atmos501 (235)
	set_process(false)
	_build.call_deferred()

func _build() -> void:
	for i in 40:                     # after atmos501 has built its districts (it waits 20 frames)
		if not await F.frame(self, true): return
	_a501 = L.get_node_or_null("Atmos501") if L else null
	var ds: Array = _a501.get("_d") if _a501 else []
	if ds.is_empty():
		if log_on: print("[atmos508] no atmos501 districts: nothing to do")
		return
	var sw := (L as Node).find_child("SkyWorld", false, false) as Node3D
	if sw == null: return
	for c in sw.get_children():
		if not (c is MultiMeshInstance3D): continue
		var m = (c as MultiMeshInstance3D).material_override
		if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: continue
		if not (m as ShaderMaterial).shader.code.contains("out508") or int((m as ShaderMaterial).get_shader_parameter("kind")) != 0: continue
		_mis.append(c); _mms.append((c as MultiMeshInstance3D).multimesh); _mat = m
	if _mms.is_empty():
		if log_on: print("[atmos508] no tower ring (skyline_look off?): nothing to do")
		return
	# custom data on the MultiMeshes in place: same nodes and draws, the transforms and colours as sky.gd made them
	# (from its "towers" meta: [shafts, setbacks], each [[transform, colour], ...]; a headless run keeps no buffers to read)
	var meta: Array = sw.get_meta("towers", [])
	if meta.size() != 2:
		if log_on: print("[atmos508] no towers meta: nothing to do")
		return
	var lists: Array = []
	for mm in _mms:
		var cm := (mm as MultiMesh).mesh as CylinderMesh
		lists.append(meta[1] if cm and cm.top_radius < 0.99 else meta[0])      # the setbacks taper (0.8), the shafts don't
	for mi in _mms.size():
		var mm: MultiMesh = _mms[mi]
		var items: Array = lists[mi]
		if items.size() != mm.instance_count:
			if log_on: print("[atmos508] the ring changed shape (", items.size(), " vs ", mm.instance_count, "): nothing to do")
			_mms.clear(); return
	var idx := {}
	for mi in _mms.size():
		var mm: MultiMesh = _mms[mi]
		var items: Array = lists[mi]
		if not mm.use_custom_data:
			var vis: int = mm.visible_instance_count
			mm.instance_count = 0
			mm.use_custom_data = true
			mm.instance_count = items.size()
			for i in items.size():
				mm.set_instance_transform(i, items[i][0]); mm.set_instance_color(i, items[i][1]); mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
			mm.visible_instance_count = vis
			stats.instances += items.size()
		# the towers: a shaft and its setbacks share x, z
		for i in items.size():
			var o: Vector3 = (items[i][0] as Transform3D).origin
			var key := Vector2i(roundi(o.x * 10.0), roundi(o.z * 10.0))
			if not idx.has(key):
				idx[key] = _tw.size()
				_tw.append({ p = Vector2(o.x, o.z), d = 0, goal = 0.0, at = 0.0, delay = 0.0, al = 0.0, v = 0.0, sent = 0.0, inst = [] })
			(_tw[idx[key]].inst as Array).append([mi, i])
	# each tower's district (nearest by bearing round the ring) and how hard it is hit
	var bear := []
	for dc in ds:
		var c: Vector3 = dc.c
		bear.append((Vector2(c.x, c.z) - RING_C).angle())
	var rng := RandomNumberGenerator.new(); rng.seed = 508001
	for t in _tw:
		var a := ((t.p as Vector2) - RING_C).angle()
		var best := 0; var bd := INF
		for di in bear.size():
			var dd := absf(angle_difference(a, float(bear[di])))
			if dd < bd: bd = dd; best = di
		t.d = best
		var hit: float = ds[best].hit
		if rng.randf() < 0.14:
			t.goal = 0.97; stats.blackout += 1
		else:
			t.goal = clampf(hit * rng.randf_range(0.7, 1.9), 0.08, 0.85)
		t.at = rng.randf_range(0.0, 9.0)
		stats.hit += 1
	# the way back: 0-6 s behind the district's wave, along its sweep
	for di in ds.size():
		var sweep: Vector3 = ds[di].sweep
		var lo := INF; var hi := -INF
		for t in _tw:
			if int(t.d) != di: continue
			var al := Vector2(sweep.x, sweep.z).dot(t.p); t.al = al
			lo = minf(lo, al); hi = maxf(hi, al)
		for t in _tw: if int(t.d) == di: t.delay = 6.0 * (float(t.al) - lo) / maxf(1.0, hi - lo)
	stats.towers = _tw.size()
	_mat.set_shader_parameter("per_tower", true)
	_mat.set_shader_parameter("bb_cut", bb_on())
	if log_on: print("[atmos508] built ", stats)
	set_process(true)

## (dev) atmos495_shots.gd's pair: false shows the ring as on main (all lit), true as it is now
func set_shown(v: bool) -> void:
	shown = v
	if _mat: _mat.set_shader_parameter("per_tower", v)

func _process(dt: float) -> void:
	if not is_instance_valid(_a501): return
	_tick -= dt
	if _tick > 0.0: return
	var step := 0.25 - _tick; _tick = 0.25
	if _mat and _mat != (_mis[0] as MultiMeshInstance3D).material_override:      # someone swapped the material (a copy): follow it
		var m = (_mis[0] as MultiMeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.code.contains("out508"):
			_mat = m; _mat.set_shader_parameter("per_tower", shown); _mat.set_shader_parameter("bb_cut", bb_on()); _still = false
	if A768.still() != _still:
		_still = not _still
		_mat.set_shader_parameter("bb_still", _still)
	var state := String(_a501.get("_state"))
	if state == "": return                                              # before the panic: as main
	var ds: Array = _a501.get("_d")
	var t501: float = _a501.get("_t")
	var since: float = t501 - float(_a501.get("_t_panic"))
	var out_n := 0; var back_n := 0
	var was_out: bool = not _begun and state == "out" and preload("res://scripts/level/f757/f757.gd").resumed()
	_begun = true
	for t in _tw:
		var dc: Dictionary = ds[int(t.d)]
		var wave_t: float = dc.wave_t
		var goal := 0.0
		var snap := false
		if wave_t >= 0.0:
			goal = 0.0 if t501 - wave_t >= float(t.delay) else float(t.goal)
		elif state == "end":
			snap = true                                                  # a Continue: lit at once
		else:
			goal = float(t.goal) if since >= float(t.at) else 0.0
		var v: float = t.v
		if snap: v = 0.0
		elif was_out and wave_t < 0.0: v = goal                              # f757: a Continue: out already
		elif goal > v: v = move_toward(v, goal, step / 2.5)
		else: v = move_toward(v, goal, step / 1.5)
		t.v = v
		if v > 0.05: out_n += 1
		if wave_t >= 0.0: back_n += 1
		if absf(v - float(t.sent)) < 0.004 and not (v == 0.0 and float(t.sent) != 0.0): continue
		t.sent = v
		for e in t.inst: (_mms[int(e[0])] as MultiMesh).set_instance_custom_data(int(e[1]), Color(v, clampf(v / maxf(0.01, float(t.goal)), 0.0, 1.0) if bb_on() else 0.0, 0, 0))
	stats.out = out_n; stats.back = back_n
	if state == "end" and out_n == 0:
		set_process(false)
		if log_on: print("[atmos508] the ring is lit again")
	_log_t -= 0.25
	if log_on and _log_t <= 0.0:
		_log_t = 10.0
		print("[atmos508] ", stats, " ", state)
