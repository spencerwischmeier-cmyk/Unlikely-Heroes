extends Node
## atmos499 (2026-12-22, environment and atmosphere round 11): contrails over the evacuating city, before the boss.
## The survey (atmos495's tool; /mnt/project-files/manager/atmos499/report.md) still ranks the story route's views looking UP
## as the emptiest in the level after atmos495's drifting clouds (junk_crash_up 74 % flat, plaza_up 69, junkyard_up 68,
## gardens_up 68): from about 30 to 70 degrees up the sky is a bare blue gradient. In the story the city is being evacuated
## (panic/traffic.gd's exodus climbs away at 550-800 m), so high overhead the long-haul ships taking people off-world leave
## contrails: a speck crossing the sky at 70 m/s, 260-360 m over the decks, drawing a thin white line that widens, drifts
## downwind (wind225) and fades over a minute and a half. Two or three are in the sky at a time.
## Each contrail is a chain of flat world-space segments (one MultiMesh of quads for all of them, a StandardMaterial with a
## soft-edged GradientTexture2D across its width: no new shader), the speck one small box MultiMesh. Seen from below a
## horizontal band reads as a line; near the horizon it thins edge-on like a real one.
## Once the level is done (the Crane Bot is down) no new ones start and the last fade out: the exodus is over.
## No lights, colliders, new shaders or additive blending; grade / tonemap / glow / fog untouched; signs untouched. Seeded
## (499xxx). PC only: phones build nothing.
## `--no-atmos499` = off; `--atmos499-log` = census.
const Device := preload("res://scripts/device.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const R245 := preload("res://scripts/level/roam245/roam245.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const O623 := preload("res://scripts/level/o623/o623.gd")
const MID := Vector3(25, 0, -5)            # the middle of the islands (docks/sky.gd frame)
const SEG := 36.0                          # m of contrail a segment
const SPEED := 70.0                        # m/s, the craft
const RUN := 2600.0                        # m, a crossing (from horizon to horizon, through the near sky)
const LIFE := Vector2(75.0, 105.0)         # s a segment lasts
const MAX_TRAILS := 3
const POOL := 5 * int(RUN / SEG) + 8      # 3 flying + the fading ones behind them

var L
var log_on := OS.get_cmdline_user_args().has("--atmos499-log")
var stats := { trails = 0, started = 0, segs_live = 0, pool = POOL }
var shown := true                          # (dev) atmos495_shots.gd's pair hides it all for the 'before' still
var _sw: Node3D
var _mm: MultiMesh                         # segments
var _cm: MultiMesh                         # the craft specks
var _mi: MultiMeshInstance3D
var _ci: MultiMeshInstance3D
var _trails: Array = []                    # { p0, dir, d (m flown), life, segs: [{ i, t0, c: Vector3 }], done: bool, k: int craft slot }
var _free: Array = []                      # free segment slots
var _rng := RandomNumberGenerator.new()
var _t := 0.0                              # s since built
var _next := 0.0
var _tick := 0.0
var _o6: O623.Trails                       # o623: the node drifts, a few segments a frame are rewritten
var _wind := Vector3(0, 0, 1)              # SkyWorld frame
var _log_t := 0.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos499") and not Device.phone()

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 233
	set_process(false)
	_rng.seed = 499000
	for x in OS.get_cmdline_user_args(): if x.begins_with("--o623-check"): add_child((load("res://scripts/level/o623/o623_check.gd") as Script).new()); break
	_build.call_deferred()

## (dev) show or hide everything atmos499 built, for paired stills in one run
func set_shown(v: bool) -> void:
	shown = v
	if _mi: _mi.visible = v
	if _ci: _ci.visible = v

func _build() -> void:
	for i in 14:
		if not await F.frame(self, true): return
	_sw = (L as Node).find_child("SkyWorld", false, false) as Node3D
	if _sw == null:
		if log_on: print("[atmos499] no SkyWorld: nothing built")
		return
	var w2: Vector2 = W225.dir()
	_wind = (_sw.global_transform.basis.inverse() * Vector3(w2.x, 0, w2.y)).normalized()
	# the band: white, soft across its width (alpha 0 -> 1 -> 0), unshaded so it is as bright as the sky behind it allows
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.width = 4; gt.height = 32
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = gt
	m.albedo_color = Color(0.97, 0.98, 1.0)
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); q.orientation = PlaneMesh.FACE_Y; _mm.mesh = q    # flat: x along, z across
	_mm.instance_count = POOL
	for i in POOL:
		_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
		_mm.set_instance_color(i, Color(1, 1, 1, 0))
		_free.append(POOL - 1 - i)
	_mi = MultiMeshInstance3D.new(); _mi.name = "Atmos499Trails"; _mi.multimesh = _mm; _mi.material_override = m
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF    # posed in _process
	_mi.custom_aabb = AABB(MID + Vector3(-1800, 150, -1800), Vector3(3600, 320, 3600))
	_sw.add_child(_mi)
	_cm = MultiMesh.new(); _cm.transform_format = MultiMesh.TRANSFORM_3D
	var bx := BoxMesh.new(); bx.size = Vector3(9.0, 1.6, 2.2); _cm.mesh = bx     # a long-haul ship's speck (x along)
	_cm.instance_count = MAX_TRAILS
	for i in MAX_TRAILS: _cm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
	var cmat := StandardMaterial3D.new(); cmat.albedo_color = Color(0.72, 0.74, 0.78); cmat.roughness = 0.5; cmat.metallic = 0.3
	_ci = MultiMeshInstance3D.new(); _ci.name = "Atmos499Craft"; _ci.multimesh = _cm; _ci.material_override = cmat
	_ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ci.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ci.custom_aabb = _mi.custom_aabb
	_sw.add_child(_ci)
	if O623.ON: _o6 = O623.Trails.new(self)
	# the sky is not empty at the start: two crossings already under way (one well along, one older and fading)
	_start(0.55)
	_start(1.0, 30.0)
	_next = _rng.randf_range(8.0, 20.0)
	if log_on: print("[atmos499] built: pool %d segments, %d crossings under way" % [POOL, _trails.size()])
	set_process(true)

## a new crossing: a straight line at 260-360 m that passes within 320 m (sideways) of the islands' middle, any heading.
## u0 > 0: already that far along (1 = across and gone), its newest segment laid `extra` s ago
func _start(u0 := 0.0, extra := 0.0) -> void:
	var slot := -1
	var used := {}
	for tr in _trails: if not tr.done: used[int(tr.k)] = true
	for i in MAX_TRAILS: if not used.has(i): slot = i; break
	if slot < 0: return
	var a := _rng.randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3.UP.cross(dir)
	var p0 := MID + side * _rng.randf_range(-320.0, 320.0) - dir * (RUN * 0.5) + Vector3(0, _rng.randf_range(260.0, 360.0), 0)
	var tr := { p0 = p0, dir = dir, d = 0.0, life = _rng.randf_range(LIFE.x, LIFE.y), segs = [], done = false, k = slot, f = 1.0 - 0.6 * recovery() }
	_trails.append(tr)
	stats.started += 1
	if u0 > 0.0:
		var flown := RUN * u0
		var n := int(flown / SEG)
		for j in n:
			_lay(tr, _t - extra - (flown - (j + 1) * SEG) / SPEED)     # laid as the craft passed: the first is the oldest
		tr.d = flown
		if u0 >= 1.0: tr.done = true

## atmos500 (`--no-atmos500` = atmos499 as it shipped): the contrails follow atmos497's recovery after the boss
static var A500: bool = not OS.get_cmdline_user_args().has("--no-atmos500")
var _a497n: Node = null
func _a497() -> Node:
	if _a497n == null or not is_instance_valid(_a497n): _a497n = L.get_node_or_null("Atmos497") if L else null
	return _a497n
## atmos497's k (0 before the boss .. 1 recovered); 0 without it or with atmos500 off
func recovery() -> float:
	var n: Node = _a497() if A500 else null
	return clampf(float(n.get("k")), 0.0, 1.0) if n else 0.0

var _cleared := false
func _clear() -> void:
	_cleared = true
	for tr in _trails:
		for sg in tr.segs:
			var i: int = sg.i
			if i < 0: continue
			_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
			_mm.set_instance_color(i, Color(1, 1, 1, 0))
			_free.append(i); sg.i = -1
		_cm.set_instance_transform(int(tr.k), Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
	_trails.clear()
	if _o6: _o6.clear()
	if log_on: print("[atmos499] the level is done (a Continue): no contrails")

func _lay(tr: Dictionary, t0: float) -> void:
	if _free.is_empty(): return
	var i: int = _free.pop_back()
	var n: int = (tr.segs as Array).size()
	var c: Vector3 = (tr.p0 as Vector3) + (tr.dir as Vector3) * (SEG * (n + 0.5))
	(tr.segs as Array).append({ i = i, t0 = t0, c = c })
	if _o6: _o6.add(tr, tr.segs[-1])

func _process(dt: float) -> void:
	_t += dt
	var over := (_o6 == null or _t < 20.0 or _next <= dt or log_on) and R245.level_done()     # (o623: asked only when it is needed)
	# a Continue on a finished save: the city is already free, so the crossings laid at the start are cleared at once
	if over and not _cleared and _t < 20.0: _clear()
	# craft fly every frame (they are specks, but they move fast)
	for tr in _trails:
		if tr.done: continue
		tr.d = float(tr.d) + SPEED * dt
		while float(tr.d) >= SEG * ((tr.segs as Array).size() + 1) and SEG * ((tr.segs as Array).size() + 1) <= RUN:
			_lay(tr, _t)
		if float(tr.d) >= RUN:
			tr.done = true
			_cm.set_instance_transform(int(tr.k), Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
		else:
			var p: Vector3 = (tr.p0 as Vector3) + (tr.dir as Vector3) * float(tr.d)
			var d: Vector3 = tr.dir
			_cm.set_instance_transform(int(tr.k), Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), p))
	# a new one now and then (none once the city is free: the exodus is over)
	_next -= dt
	if _next <= 0.0:
		_next = _rng.randf_range(22.0, 45.0)
		# atmos500: with atmos497 there, the exodus eases out along its recovery (fewer and fainter crossings, none from
		# k 0.9) instead of stopping at the defeat; without it (or `--no-atmos500`), none once the level is done
		var go := not over
		if A500 and _a497() != null:
			var rk := recovery()
			go = rk <= 0.0 or (rk < 0.9 and _rng.randf() >= rk)     # (no roll before the boss: the seeded sky is as atmos499's)
		if go:
			var live := 0
			for tr in _trails: if not tr.done: live += 1
			if live < MAX_TRAILS: _start()
	# the segments: 10 Hz (they widen and fade over a minute or more)
	if _o6:
		_o6.step(dt)
		_log(0.0 if not log_on else dt, over)
		return
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.1
	var keep: Array = []
	var segs_live := 0
	for tr in _trails:
		var segs: Array = tr.segs
		var life: float = tr.life
		var alive := false
		var d: Vector3 = tr.dir
		var across := d.cross(Vector3.UP)
		for s in segs:
			var i: int = s.i
			if i < 0: continue
			var age: float = _t - float(s.t0)
			if age >= life:
				_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5000, 0)))
				_mm.set_instance_color(i, Color(1, 1, 1, 0))
				_free.append(i); s.i = -1
				continue
			alive = true; segs_live += 1
			var w := 1.8 + 11.0 * (1.0 - exp(-age / 35.0))                      # m wide: a thin line that spreads
			var a := float(tr.get("f", 1.0)) * 0.62 * smoothstep(0.0, 2.5, age) * (1.0 - smoothstep(life * 0.45, life, age)) * (1.0 - 0.35 * smoothstep(0.0, 40.0, age))
			var c: Vector3 = (s.c as Vector3) + _wind * (1.4 * age)               # it drifts downwind
			_mm.set_instance_transform(i, Transform3D(Basis(d * (SEG * 1.02), Vector3.UP, across * w), c))
			_mm.set_instance_color(i, Color(1, 1, 1, a))
		if alive or not tr.done: keep.append(tr)
	_trails = keep
	stats.trails = _trails.size(); stats.segs_live = segs_live
	_log(0.1, over)

func _log(dt: float, over: bool) -> void:
	_log_t -= dt
	if log_on and _log_t <= 0.0:
		_log_t = 15.0
		print("[atmos499] ", stats, " over ", over)
