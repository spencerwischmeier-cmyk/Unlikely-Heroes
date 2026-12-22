extends RefCounted
## fx497: fight effects that still read at 20-40 m, and stay bounded when fights stack (PC tier, `--no-fx497` = off).
## What fx497_bench.gd showed (a 1080p frame's pixels, TAA on, against the same frame without TAA): blasts, smoke, dust and
## marks read fine at 40 m, but TAA all but erased the small stuff. fx495's sparks are 1-2 px wide out there and drawn
## see-through, so they write no motion for TAA to follow and get averaged into the wall behind them; and a bolt's flash
## on a wall that faces the lens was faded out whole by vfx255's soft fade (it sits exactly in the wall).
##   sparks   from NEAR out: a solid needle (writes motion, so TAA keeps it) held at least STREAK_PX wide, as aa280 does
##            for thin props; it shrinks late, not from the first frame; no shadow
##   chips    fx496's bits grow with distance, at most CHIP_MAX x
##   flash    a one-card flash past NEAR is drawn a little in front of the wall, and smaller
##   budget   past BUDGET live particles from FX bursts, new ones are thinned, far ones first (never below 2 a burst)
## Hook: one line in fx.gd _emit; fx_prewarm.
const Device := preload("res://scripts/device.gd")
const X495 := preload("res://scripts/level/fx495/fx495.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fx497") and Device.tier() == "pc"

const NEAR := 15.0         # nearer than this TAA leaves fx495's own streaks alone
const STREAK_PX := 1.4
const STREAK_MAX := 3.0
const CHIP_PX := 2.0
const CHIP_MAX := 1.8
const FLASH_OUT := 0.25     # m toward the lens
const FLASH_SIZE := 0.6
const BUDGET := 500
const FAR := 25.0           # past this a burst is thinned from half the budget on
const LEAST := 0.35         # the most a burst is thinned

static var LOG: bool = OS.get_cmdline_user_args().has("--fx497-log")
static var stats := { bursts = 0, needles = 0, thinned = 0, peak = 0 }
static var _needles := {}   # width step -> mesh
static var _life: Curve
static var _solids := {}    # see-through look's instance id -> its solid copy
static var _slots := PackedInt32Array()   # particles that die in each 1/8 s to come
static var _slot := 0
static var _live := 0

## fx.gd _emit, once the burst has its look and sizes: returns where to put it
static func far(p: CPUParticles3D, pos: Vector3, mesh: Mesh) -> Vector3:
	if not ON: return pos
	if p.has_meta(&"fx497"):     # a pooled emitter that threw needles last time
		p.remove_meta(&"fx497"); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	stats.bursts += 1
	var cam := FX.get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(pos) if cam else 0.0
	_budget(p, d)
	if d < NEAR: return pos
	# metres to a drawn pixel out there (the window's own: get_visible_rect() is the 900-high UI space whatever the screen)
	var vp := FX.get_viewport()
	var h := float((vp as Window).size.y if vp is Window else (vp as SubViewport).size.y) * minf(vp.scaling_3d_scale, 1.0)
	var px := 2.0 * tan(deg_to_rad(cam.fov * 0.5)) * d / maxf(h, 1.0)
	match int(p.get_meta(&"fx495", X495.NONE)):
		X495.STREAK:
			p.set_meta(&"fx497", true)
			if _life == null: _life = X495._curve([[0.0, 1.0], [0.5, 0.85], [0.85, 0.6], [1.0, 0.0]])
			p.mesh = _needle(snappedf(clampf(STREAK_PX * px / 0.048, 1.0, STREAK_MAX), 0.25))
			p.material_override = _solid(p.material_override)
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.scale_amount_curve = _life
			stats.needles += 1; if LOG: print("[fx497] needle at %.0f m, %.2f px wide, x%.2f" % [d, 0.048 / px, clampf(STREAK_PX * px / 0.048, 1.0, STREAK_MAX)])
		X495.CHIP:
			var k := clampf(CHIP_PX * px / 0.032, 1.0, CHIP_MAX)
			p.scale_amount_min *= k; p.scale_amount_max *= k
		_:
			if p.amount == preload("res://scripts/level/fx498/fx498.gd").cards() and mesh == FX._smoke_mesh and p.initial_velocity_max < 0.01:
				p.scale_amount_min *= FLASH_SIZE; p.scale_amount_max *= FLASH_SIZE
				return pos + (cam.global_position - pos).normalized() * FLASH_OUT
	return pos

## fx_prewarm: the needle's look and mesh once
static func prewarm(at: Vector3) -> void:
	if not ON: return
	var p := FX._emit(at, FX._spark_mesh, FX._bill(Color(1, 0.7, 0.25), 3.0), 2, 0.3, Vector2(1, 2), Vector3(0, -9, 0), Vector2(0.6, 1.6))
	p.mesh = _needle(1.0); p.material_override = _solid(p.material_override)

# ---------------------------------------------------------------- budget
static func _budget(p: CPUParticles3D, d: float) -> void:
	if _slots.is_empty(): _slots.resize(64)
	var now := Engine.get_physics_frames() * 8 / Engine.physics_ticks_per_second
	for i in mini(now - _slot, 64):
		var s := (_slot + 1 + i) % 64
		_live -= _slots[s]; _slots[s] = 0
	_slot = now
	var from := BUDGET * (0.5 if d > FAR else 1.0)
	if _live > from and p.amount > 2:
		var k := maxf(from / _live, LEAST)
		var n := maxi(2, roundi(p.amount * k))
		if n < p.amount: p.amount = n; stats.thinned += 1
	var end := (now + clampi(ceili(p.lifetime * 8.0), 1, 63)) % 64
	_slots[end] += p.amount; _live += p.amount
	stats.peak = maxi(stats.peak, _live)

# ---------------------------------------------------------------- looks
static func _solid(m: Material) -> Material:
	var id := m.get_instance_id()
	if _solids.has(id): return _solids[id]
	var b := m as BaseMaterial3D
	var n := StandardMaterial3D.new()
	n.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	n.albedo_color = Color(b.albedo_color, 1.0)
	n.vertex_color_use_as_albedo = b.vertex_color_use_as_albedo
	_solids[id] = n
	return n

## a four-sided needle along +Y, fattest toward its head, `k` x fx495's streak in width and a little longer with it
static func _needle(k: float) -> ArrayMesh:
	if _needles.has(k): return _needles[k]
	var w := 0.024 * k; var l := 0.2 * sqrt(k)
	var rim := [Vector3(w, l * 0.3, 0), Vector3(0, l * 0.3, w), Vector3(-w, l * 0.3, 0), Vector3(0, l * 0.3, -w)]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		for q in [Vector3(0, l, 0), rim[i], rim[(i + 1) % 4], Vector3(0, -l, 0), rim[(i + 1) % 4], rim[i]]: st.add_vertex(q)
	_needles[k] = st.commit()
	return _needles[k]
