extends RefCounted
## fx495: fight effects with punch and clean shapes, PC tier only (`--no-fx495` = off; web and phone never use it).
## What the bench showed on main (fx495_bench.gd, Forward+): every blast drew the same 1 m ball of fire whatever its size
## (keep494 brings FX's size ranges back to a 1 m mean), smoke and dust shrank to small dark dots instead of thinning out,
## sparks were round dots, every shot that landed on a bot flashed a 1 m white ball (fx59's pops ignore their size), debris
## was plain dark bricks, and a bot's death stacked three shock rings.
## Now, with FX's own pooled emitters:
##   STREAK  falling sparks are thin streaks along their flight (embers that hang keep their dot)
##   PUFF    smoke and dust: a billowy card at a random turn that swells and thins out (alpha), never shrinks to a dot
##   FIRE    a blast's fire is alpha-blended, not added, so it stays orange on a bright sky and cannot stack into a white
##           cloud (fix129 / fix399); it swells, cools from yellow to dark red and leaves the smoke behind it
##   SIZE    fire, smoke and flash follow the blast's scale; fix399's near-lens cap still applies on top
##   SHARD   debris is bent plate that tumbles and shrinks away at the end; the bot's own scrap (ScrapBurst) stays
##   RINGS   one ground ring per blast (fx59's, at fix135's radius)
##   POPS    a hit's pop is drawn at the size it asks for
## Reduced flashing (Game.calm()): no core flash, no pop on a kill, no flash light; the fire body is dimmer.
## Costs: fewer particles and rings per blast than before; materials, meshes and curves are cached and shared. The
## see-through looks go in FX._bills, so vfx255 gives them its soft fades like any other FX look.
const S496 := preload("res://scripts/level/sound496/sound496.gd")   # sound496: sounds for these moments (`--no-sound496`)
const Device := preload("res://scripts/device.gd")
const F399 := preload("res://scripts/level/fix399/fix399.gd")
const F498 := "res://scripts/level/fx498/fx498.gd"
const PUFF_TEX := "res://textures/fx/fx495_puff.png"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fx495") and Device.tier() == "pc"

const NONE := 0
const STREAK := 1
const PUFF := 2
const FIRE := 3
const SHARD := 4
const CHIP := 5           # fx496: small bits in a mesh of their own
const EMBER_G := -2.5       # gravity above this: embers that hang in the air
const STREAK_MAX := 2.0     # a spark burst sized past this is a firework (fixit_fund), left alone
const SHOW := 1.0           # draw order nudge (m): fire in front of the smoke of the same blast

static var _next := -1      # style of the next burst, -1 = by its look
static var _real := 0.0     # > 0: draw the next burst at this many times the size it asks for (not keep494's 1 m mean)
static var _looks := {}     # "material instance id|style" -> its styled copy
static var _keeps := {}
static var _streak: ArrayMesh
static var _shards: Array[ArrayMesh] = []
static var _shard_i := 0
static var _grow: Curve
static var _swell: Curve
static var _hold: Curve
static var _thin: Gradient
static var _cool: Gradient

# ---------------------------------------------------------------- fx.gd _emit
## before fix399 / keep494 look at the burst: its style
static func style(p: CPUParticles3D, mesh: Mesh, mat: Material) -> void:
	if not ON: return
	var st := _next; _next = -1
	if st < 0: st = _guess(p, mesh, mat)
	if p.has_meta(&"fx495"): _reset(p)   # a pooled emitter that was styled last time
	if st == NONE: return
	p.set_meta(&"fx495", st)
	match st:
		STREAK:
			p.mesh = _streak_mesh()
			p.material_override = _look(mat, STREAK)
			p.particle_flag_align_y = true
		PUFF, FIRE:
			p.material_override = _look(mat, st)
			p.angle_min = 0.0; p.angle_max = 360.0
			preload("res://scripts/level/puff510/puff510.gd").burst(p, st == FIRE)     # puff510: one of four shaded billows
			p.sorting_offset = SHOW if st == FIRE else 0.0
		SHARD:
			p.mesh = _shard_mesh()
			if preload("res://scripts/level/g1155/g1155.gd").on("blast"): p.explosiveness = 1.0     # g1155: all at once, so fx482 starts them where the blast is
		CHIP:
			p.explosiveness = 1.0   # (all at once, so fx482 starts them where the burst is)

## after keep494: the curves, the colour over life, and the asked size when it is meant
static func shape(p: CPUParticles3D, mesh: Mesh) -> void:
	if not ON: return
	var real := _real; _real = 0.0
	var st := int(p.get_meta(&"fx495", NONE))
	if real > 0.0 and st != STREAK and st != SHARD and st != CHIP:
		p.mesh = mesh
		p.scale_amount_min *= real; p.scale_amount_max *= real
	if st == NONE or st == STREAK: return
	_curves()
	match st:
		PUFF: p.scale_amount_curve = _grow; p.color_ramp = _thin
		FIRE: p.scale_amount_curve = _swell; p.color_ramp = _cool
		SHARD, CHIP: p.scale_amount_curve = _hold

static func _guess(p: CPUParticles3D, mesh: Mesh, mat: Material) -> int:
	var b := mat as BaseMaterial3D
	if b == null: return NONE
	if mesh == FX._chunk_mesh: return SHARD
	if b.billboard_mode != BaseMaterial3D.BILLBOARD_PARTICLES: return NONE
	if mesh == FX._spark_mesh:
		return STREAK if p.gravity.y < EMBER_G and p.scale_amount_min + p.scale_amount_max < STREAK_MAX * 2.0 else NONE
	return PUFF if b.blend_mode == BaseMaterial3D.BLEND_MODE_MIX else NONE

static func _reset(p: CPUParticles3D) -> void:
	p.remove_meta(&"fx495")
	p.particle_flag_align_y = false
	p.angle_min = 0.0; p.angle_max = 0.0
	preload("res://scripts/level/puff510/puff510.gd").reset(p)     # puff510
	p.sorting_offset = 0.0
	p.color_ramp = null

## the styled copy of one of FX's shared looks
static func _look(mat: Material, st: int) -> Material:
	var key := "%d|%d" % [mat.get_instance_id(), st]
	var m: StandardMaterial3D = _looks.get(key)
	if m: return m
	m = mat.duplicate() as StandardMaterial3D
	if st == STREAK:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		m.billboard_keep_scale = false
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		m.albedo_texture = load(PUFF_TEX)
		preload("res://scripts/level/puff510/puff510.gd").look(m)     # puff510
	_looks[key] = m
	FX._bills["fx495|" + key] = m   # (vfx255 looks there for its soft fades)
	return m

static func _curves() -> void:
	if _grow: return
	_grow = _curve([[0.0, 0.62], [0.2, 0.95], [1.0, 1.35]])
	_swell = _curve([[0.0, 0.7], [0.12, 1.05], [0.6, 0.95], [1.0, 0.55]])
	_hold = _curve([[0.0, 1.0], [0.8, 1.0], [1.0, 0.0]])
	_thin = _ramp([[0.0, Color(1, 1, 1, 0.0)], [0.06, Color(1, 1, 1, 1)], [0.35, Color(1, 1, 1, 0.8)], [1.0, Color(1, 1, 1, 0)]])
	_cool = _ramp([[0.0, Color(1, 1, 0.9, 1)], [0.18, Color(1, 0.8, 0.6, 1)], [0.5, Color(0.7, 0.3, 0.16, 0.85)], [1.0, Color(0.12, 0.05, 0.05, 0)]])

static func _curve(pts: Array) -> Curve:
	var c := Curve.new(); c.max_value = 2.0
	for q in pts: c.add_point(Vector2(q[0], q[1]), 0, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c

static func _ramp(pts: Array) -> Gradient:
	var g := Gradient.new()
	var o := PackedFloat32Array(); var c := PackedColorArray()
	for q in pts: o.append(q[0]); c.append(q[1])
	g.offsets = o; g.colors = c
	return g

## two crossed cards along +Y (the way a spark flies), tapered by the soft texture
static func _streak_mesh() -> ArrayMesh:
	if _streak: return _streak
	var w := 0.024; var l := 0.2
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for s in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
		var i := v.size()
		v.append_array([-s - Vector3(0, l, 0), s - Vector3(0, l, 0), s + Vector3(0, l, 0), -s + Vector3(0, l, 0)])
		uv.append_array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix
	_streak = ArrayMesh.new(); _streak.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _streak

## three torn, bent plates, taken in turn. They lean off the axis the emitter spins them round, so they tumble
static func _shard_mesh() -> ArrayMesh:
	if _shards.is_empty():
		var rng := RandomNumberGenerator.new(); rng.seed = 495
		for i in 3: _shards.append(_shard(rng, i))
	_shard_i = (_shard_i + 1) % _shards.size()
	return _shards[_shard_i]

static func _shard(rng: RandomNumberGenerator, i: int) -> ArrayMesh:
	var lean := Basis(Vector3(1, 0, 0), deg_to_rad(50.0 + 12.0 * i)) * Basis(Vector3(0, 1, 0), rng.randf() * TAU)
	var rim := PackedVector3Array()
	var n := 5 + i % 2
	for k in n:
		var a := TAU * k / n + rng.randf_range(-0.2, 0.2)
		var x := cos(a) * 0.15 * rng.randf_range(0.7, 1.15)
		rim.append(Vector3(x, absf(x) * 0.45, sin(a) * 0.1 * rng.randf_range(0.7, 1.15)))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var t := Vector3(0, 0.014, 0)
	for k in n:
		var a := rim[k]; var b := rim[(k + 1) % n]
		for tri in [[t, a + t, b + t], [-t, b - t, a - t], [a + t, a - t, b + t], [b + t, a - t, b - t]]:
			for q in tri: st.add_vertex(lean * (q as Vector3))
	st.generate_normals()
	return st.commit()

# ---------------------------------------------------------------- bursts
static func _burst(st: int, pos: Vector3, mesh: Mesh, mat: Material, n: int, life: float, speed: Vector2, g: float, size: Vector2, spread := 180.0, fade := true, dir := Vector3.UP) -> CPUParticles3D:
	_next = st; _real = 1.0
	return FX._emit(pos, mesh, mat, n, life, speed, Vector3(0, g, 0), size, spread, dir, fade)

## the next FX._emit draws at `k` x the size it asks for
static func real(k := 1.0) -> void:
	if ON: _real = k

## how big a blast of `scale` draws: tiny pops stay readable, the biggest don't fill the arena
static func size_of(scale: float) -> float:
	return maxf(scale, 0.45) if scale <= 1.0 else 1.0 + (scale - 1.0) * 0.7

static func fire(pos: Vector3, n: int, life: float, speed: Vector2, g: float, size: Vector2, spread := 180.0) -> void:
	_burst(FIRE, pos, FX._fire_mesh, FX._bill(Color(1.0, 0.44, 0.12), 1.2 if Game.calm() else 2.0, false, true), n, life, speed, g, size, spread)

static func smoke(pos: Vector3, c: Color, alpha: float, n: int, life: float, speed: Vector2, g: float, size: Vector2, spread := 180.0) -> void:
	_burst(PUFF, pos, FX._smoke_mesh, FX._bill(c, 1.0, false, true, alpha), n, life, speed, g, size, spread)

static func shards(pos: Vector3, mat: Material, n: int, life: float, speed: Vector2, size: Vector2, spread := 70.0) -> void:
	var c := _burst(SHARD, pos, FX._chunk_mesh, mat, n, life, speed, -18.0, size, spread, false)
	c.angular_velocity_min = -720; c.angular_velocity_max = 720
	c.particle_flag_rotate_y = true

static var _scrap: StandardMaterial3D
## torn steel that catches the light (FX's own chunk look is near black away from a sky to mirror)
static func scrap_mat() -> StandardMaterial3D:
	if _scrap == null:
		_scrap = StandardMaterial3D.new(); _scrap.albedo_color = Color(0.44, 0.43, 0.42); _scrap.metallic = 0.35; _scrap.roughness = 0.5
	return _scrap

## fx.gd explosion(), after its shared hooks. `bot`: a bot's death, which throws its own scrap as well
static func explosion(pos: Vector3, scale: float, mats: Array, bot := false) -> void:
	S496.plates(pos, scale)
	var s := size_of(scale)
	var near := F399.core(pos, s, 0.7)   # smaller near the lens
	var v := sqrt(s)
	if not Game.calm():
		_burst(NONE, pos, FX._fire_mesh, preload("res://scripts/level/g1155/g1155.gd").flash(FX._bill(Color(1.0, 0.68, 0.34), 1.5)), 1, 0.1, Vector2.ZERO, 0.0, Vector2.ONE * 1.9 * s * near)
	fire(pos, 9, 0.5, Vector2(1.0, 3.6) * v, 1.6, Vector2(0.75, 1.5) * s * near)
	smoke(pos + Vector3(0, 0.15 * s, 0), Color(0.36, 0.36, 0.4), 0.5, 7, 1.5, Vector2(0.6, 2.2) * v, 1.3, Vector2(0.8, 1.6) * s)
	FX._emit(pos, FX._spark_mesh, FX._bill(Color(1, 0.7, 0.25), 3.0), 20, 0.55, Vector2(4, 12) * v, Vector3(0, -9, 0), Vector2(0.6, 1.6))
	if load(F498).plates: shards(pos, mats[0] if mats.size() > 0 else scrap_mat(), 5 if bot else 10, 1.3, Vector2(4, 9) * v, Vector2(0.6, 1.6) * v)
	if scale < 0.35 or preload("res://scripts/systems/fx59.gd").off: FX.ring(pos, Color(1, 0.7, 0.3), scale * 0.45)   # (from 0.35 up fx59 draws the ground ring)
	if Game.calm(): return
	var light := OmniLight3D.new(); light.light_color = Color(1, 0.6, 0.25); light.light_energy = 8.0 * scale * near; light.omni_range = 9.0 * scale
	FX.add_child(light); light.global_position = pos
	var tw := FX.create_tween(); tw.tween_property(light, "light_energy", 0.0, 0.35); tw.tween_callback(light.queue_free)

## fx.gd death_burst(), after its explosion: the bot's colour in the sparks (no white pop, no second ring)
static func death_sparks(pos: Vector3, scale: float, color: Color) -> void:
	FX._emit(pos, FX._spark_mesh, FX._bill(color, 4.0), 24, 0.5, Vector2(6, 14) * sqrt(scale), Vector3(0, -6, 0), Vector2(0.8, 1.8), 100, Vector3.UP)

## fx59._boom from scale 0.6 up, after its ring and scorch: embers, the smoke column, heavy plates, the rising fire
static func boom(pos: Vector3, scale: float, big: bool) -> void:
	var s := size_of(scale); var v := sqrt(s)
	FX._emit(pos, FX._spark_mesh, FX._bill(Color(1.0, 0.55, 0.18), 3.0), 10 if scale < 1.2 else 18, 1.3, Vector2(1.5, 4.5) * v, Vector3(0, -1.6, 0), Vector2(0.5, 1.1), 180, Vector3.UP)
	if big or not load(F498).stacked: smoke(pos + Vector3(0, 0.4 * s, 0), Color(0.24, 0.24, 0.28), 0.5, 5 if scale < 1.2 else 8, 2.2, Vector2(0.4, 1.6), 1.8, Vector2(0.7, 1.4) * s, 40.0)
	if scale >= 0.9: shards(pos, scrap_mat(), 4 if scale < 1.5 else 7, 1.5, Vector2(5, 10) * v, Vector2(1.0, 1.8) * v, 55.0)
	if big: fire(pos, 6, 0.8, Vector2(1.0, 3.0), 5.0, Vector2(0.8, 1.5) * s * F399.core(pos, s, 0.45), 25.0)

## fx59._big, the Crane Bot's end: a rolling fireball and a column of smoke that climbs after it
static func finale(pos: Vector3, scale: float) -> void:
	var s := size_of(scale)
	fire(pos + Vector3(0, 0.8, 0), 10, 1.1, Vector2(1.0, 4.0), 3.0, Vector2(1.2, 2.2) * s * F399.core(pos, s, 0.65), 60.0)
	smoke(pos + Vector3(0, 1.0, 0), Color(0.2, 0.2, 0.24), 0.6, 12, 3.2, Vector2(0.6, 2.4), 2.4, Vector2(1.2, 2.4) * s, 50.0)

# ---------------------------------------------------------------- fx59._pop
## the pop card at its own size (the shared look ignores the card's scale: always 1 m)
static func pop_mat(m: StandardMaterial3D) -> StandardMaterial3D:
	if not ON: return m
	var k: StandardMaterial3D = _keeps.get(m.get_instance_id())
	if k == null:
		k = m.duplicate() as StandardMaterial3D; k.billboard_keep_scale = true
		_keeps[m.get_instance_id()] = k
	return k

## the widest pop (a kill's white pop asked for 3 m; 1 m was all any of them ever drew)
static func pop_size(size: float) -> float:
	return minf(size, 1.0) if ON else size
