extends Node3D
## air150 (2026-12-08, priority 2 "the world comes to life"): the air itself is alive. PC tier only (phones get nothing), no new props.
## Extends vfx76 (which owns the steady leaf trickle, shaft motes and pier mist) with things that answer the wind:
##   gust leaves   every gust of snd148's shared wind (Snd148.g, the same value that lifts the awnings) shakes a handful of
##                 leaves loose from the Sky Tree and the Terrace and Gardens beds, plus pink and white petals off the flower
##                 beds, and carries them downwind for a few seconds. Only the beds within ~55 m of Vesk answer.
##   dust motes    a few more fine motes hang in the sunny open air of the junk heaps, the depot, the berth and the pens (vfx76 has
##                 the plaza, yard and shaft ones); a gust sets them streaming for a moment.
##   sea spray     where the swell meets the piers a little spray of drops flicks up now and then at the outward edges
##                 (below the mist vfx76 already has), a touch livelier in a gust.
##   bird flyover  now and then (every 50-90 s) a small flock of three to five birds, or a lone bird, crosses the sky ahead of
##                 the camera, high above the roofs, flapping slowly. Never during a fight, cutscene or boss.
## Cost: <= 14 small GPUParticles3D (about 190 particles, most asleep: a 3 Hz sweep hides everything beyond its reach, so 3-5 emit at
## once, roughly 50-80 quads), one 5-instance MultiMesh for the birds while they fly. Shared materials/meshes, no lights, no
## instance uniforms, no per-frame allocation. Quiet in fights, boss fights and cutscenes. Flags: `--no-air150` (off),
## `--air150-stats` (counts), `--air150-burst` (stills: gust bursts every 5 s regardless of wind), `--air150-birds=<s>` (first flyover).

const Device := preload("res://scripts/device.gd")
const Stray := preload("res://scripts/level/stray510/stray510.gd")
const Fix499 := preload("res://scripts/level/fix499/fix499.gd")
const Vfx := preload("res://scripts/level/vfx76/vfx76.gd")
const Wind := preload("res://scripts/level/snd148/snd148.gd")

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-air150") and not Device.phone()

var L: Node3D
var em: Array = []                  # { p, pos, r, kind, on, gust: bool }
var stats := { leaf = 0, petal = 0, mote = 0, spray = 0, particles = 0, flights = 0 }
var _t := 0.0
var _boss := false
var _burst := false
var _burst_t := 3.0
var _was_gust := false
var _boost := 0.0                   # 0..1 eased gust, speeds the motes
var _rng := RandomNumberGenerator.new()
var _bird_t := 30.0
var _bird: MultiMeshInstance3D
var _fly := -1.0
var _fly_from := Vector3.ZERO
var _fly_vel := Vector3.ZERO
var _fly_n := 5
static var _shared := {}

func _ready() -> void:
	_rng.seed = 150150
	if L == null: L = get_parent()
	var a := OS.get_cmdline_user_args()
	_burst = a.has("--air150-burst")
	for s in a:
		if s.begins_with("--air150-birds="): _bird_t = float(s.substr(15))
	_leaves(); _motes(); _spray()
	for e in em: stats.particles += e.p.amount
	if not Engine.is_editor_hint(): Game.boss_started.connect(func(_n): _boss = true; _sweep(true))
	Game.boss_defeated.connect(func(_n): _boss = false)
	if a.has("--air150-stats"):
		for e in em: print("[air150] %s at %s r=%d amount=%d" % [e.kind, e.pos.snapped(Vector3.ONE * 0.1), e.r, e.p.amount])
		print("[air150] ", stats)

func _quiet() -> bool:
	if _boss or Game.input_locked: return true
	var d = Snd.director
	return d != null and is_instance_valid(d) and d.combat

func _process(dt: float) -> void:
	var g: float = Wind.g
	_boost = move_toward(_boost, g, dt * 1.5)
	var rising := g > 0.35 and not _was_gust
	_was_gust = g > 0.25 if g > 0.25 else false
	if _burst:
		_burst_t -= dt
		if _burst_t <= 0.0: _burst_t = 5.0; rising = true
	if rising and not _quiet(): _gust_burst()
	_t += dt
	if _t >= 0.33:
		_t = 0.0
		_sweep(false)
	_birds(dt)

func _sweep(force_off: bool) -> void:
	var pl = Game.player if "player" in Game else null
	if pl == null or not is_instance_valid(pl): return
	var pp: Vector3 = pl.global_position
	var quiet := force_off or _quiet()
	for e in em:
		var want: bool = not quiet and pp.distance_squared_to(e.pos) < (e.r * e.r if not e.on else e.r * e.r * 1.44)
		if e.gust:      # bursts: visible only while near, the burst itself is fired by _gust_burst
			if not want and e.on: e.p.visible = false; e.p.emitting = false
			e.on = want; continue
		if want != e.on:
			e.on = want; e.p.visible = want; e.p.emitting = want
		if want and e.kind == "mote": e.p.speed_scale = 1.0 + _boost * 1.4
		elif want and e.kind == "spray": e.p.speed_scale = 1.0 + _boost * 0.35

func _gust_burst() -> void:
	var n := 0
	for e in em:
		if not e.gust or not e.on or n >= 5: continue
		e.p.visible = true; e.p.restart(); e.p.emitting = true; n += 1

# ------------------------------------------------------------------ shared resources
static func _ramp(cols: Array, offs: Array) -> GradientTexture1D: return Vfx._ramp(cols, offs)

func _emit(kind: String, pos: Vector3, pm: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float, reach: float, box: AABB, gust := false) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.name = "Air150_" + kind
	p.amount = amount; p.lifetime = life; p.process_material = pm; p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = box; p.local_coords = false
	p.position = pos; p.visible = false; p.emitting = false
	if gust: p.one_shot = true; p.explosiveness = 0.35
	else: p.preprocess = life * _rng.randf_range(0.5, 1.0); p.speed_scale = _rng.randf_range(0.9, 1.1)
	add_child(p)
	em.append({ p = p, pos = pos, r = reach, kind = kind, on = false, gust = gust })
	if stats.has(kind): stats[kind] += 1
	return p

## own copies of vfx76's materials that fade out within 4 m of the lens, so a leaf drifting past the camera never fills the view
func _near_fade(key: String, size: Vector2) -> Mesh:
	var k := "nf_%s%s" % [key, size]
	if _shared.has(k): return _shared[k]
	var m := (Vfx._mat(key) as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 1.5; m.distance_fade_max_distance = 4.5
	var q := QuadMesh.new(); q.size = size; q.material = m
	_shared[k] = q
	return q

# ------------------------------------------------------------------ leaves and petals shaken loose by gusts
func _leaves() -> void:
	var leaf_cols := _ramp([Color(0.5, 0.78, 0.3), Color(0.8, 0.82, 0.3), Color(0.38, 0.68, 0.34), Color(0.95, 0.65, 0.25)], [0.0, 0.35, 0.7, 1.0])
	var petal_cols := _ramp([Color(1.0, 0.72, 0.82), Color(1.0, 1.0, 0.95), Color(1.0, 0.85, 0.4), Color(0.85, 0.7, 1.0)], [0.0, 0.3, 0.65, 1.0])
	var fade := _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.07, 0.85, 1.0])
	# [centre (final coordinates), box half extents, leaves, petals]
	var spots := [
		[Vector3(-60.8, 24.0, -43.0), Vector3(5.5, 1.5, 5.5), 10, 6],      # Sky Tree canopy
		[Vector3(-62.0, 9.6, -6.0), Vector3(9.0, 0.3, 8.0), 5, 10],        # Gardens beds
		[Vector3(-72.0, 9.6, -43.0), Vector3(8.0, 0.3, 7.0), 5, 10],
		[Vector3(-39.0, 8.0, 37.0), Vector3(9.0, 1.5, 7.0), 8, 0, true]]   # Terrace (an original position, stray510)
	for s in spots:
		for k in 2:
			var petal: bool = k == 1
			var cnt: int = s[3] if petal else s[2]
			if cnt <= 0: continue
			var pm := ParticleProcessMaterial.new()
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = s[1]
			pm.direction = Vector3(1, 0.25, 0.3); pm.spread = 28.0
			pm.initial_velocity_min = 1.8; pm.initial_velocity_max = 3.6
			pm.gravity = Vector3(0.3, -0.45, 0.1); pm.damping_min = 0.45; pm.damping_max = 0.8
			pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.2; pm.turbulence_noise_scale = 3.0
			pm.turbulence_influence_min = 0.06; pm.turbulence_influence_max = 0.14
			pm.angle_min = 0; pm.angle_max = 360; pm.angular_velocity_min = -160; pm.angular_velocity_max = 160
			pm.scale_min = 0.8; pm.scale_max = 1.4
			pm.color_initial_ramp = petal_cols if petal else leaf_cols
			pm.color_ramp = fade
			var mesh: Mesh = _near_fade("steam", Vector2(0.11, 0.11)) if petal else _near_fade("leaf", Vector2(0.3, 0.18))
			var half: Vector3 = s[1]
			_emit("petal" if petal else "leaf", s[0] + (Stray.typed(s[0]) if s.size() > 4 else Vector3.ZERO), pm, mesh, cnt, 6.5, 55.0,
				AABB(-half - Vector3(6, 16, 6), half * 2.0 + Vector3(26, 20, 14)), true)

# ------------------------------------------------------------------ more dust in the sunny open air
func _motes() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(6.0, 2.2, 6.0)
	pm.direction = Vector3(0.4, -0.1, 0.1); pm.spread = 180.0; pm.initial_velocity_min = 0.04; pm.initial_velocity_max = 0.18
	pm.gravity = Vector3(0.03, -0.035, 0.01)
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.5; pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.02; pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.6; pm.scale_max = 1.2
	pm.color_ramp = _ramp([Color(1, 0.9, 0.6, 0), Color(1, 0.9, 0.6, 0.55), Color(1, 0.85, 0.5, 0.45), Color(1, 0.8, 0.5, 0)], [0.0, 0.3, 0.7, 1.0])
	var n := 0
	for nm in ["junk_heap", "depot", "berth", "yard_pen", "junk_raft"]:
		if not L.islands.has(nm): continue
		var r: Rect2 = L.islands[nm]; var c := r.get_center()
		var y: float = L.heights.get(nm, 0.0)
		_emit("mote", Vector3(c.x, y + 2.6, c.y) + Stray.shift2(c, y), pm, _near_fade("mote", Vector2(0.05, 0.05)), 28, 7.0, 42.0, AABB(Vector3(-9, -5, -9), Vector3(18, 10, 18)))
		n += 1

# ------------------------------------------------------------------ spray where the swell meets the piers
func _spray() -> void:
	var made := 0
	for nm in ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "depot"]:
		if not L.islands.has(nm): continue
		var r: Rect2 = L.islands[nm]; var y: float = L.heights.get(nm, 0.0); var c := r.get_center()
		var out := Vector2(c.x, c.y).normalized() if c.length() > 1.0 else Vector2.RIGHT      # same outward edge as vfx76's mist
		var ex: float; var ez: float; var at: Vector3; var dir: Vector3
		if absf(out.x) * r.size.y > absf(out.y) * r.size.x:
			at = Vector3(c.x + signf(out.x) * (r.size.x * 0.5 + 0.35), y - 0.8, c.y); ex = 0.15; ez = r.size.y * 0.36; dir = Vector3(signf(out.x) * 0.55, 1, 0)
		else:
			at = Vector3(c.x, y - 0.8, c.y + signf(out.y) * (r.size.y * 0.5 + 0.35)); ex = r.size.x * 0.36; ez = 0.15; dir = Vector3(0, 1, signf(out.y) * 0.55)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(ex, 0.1, ez)
		pm.direction = dir; pm.spread = 22.0; pm.initial_velocity_min = 2.6; pm.initial_velocity_max = 4.4
		pm.gravity = Vector3(0.2, -8.0, 0.1); pm.scale_min = 0.5; pm.scale_max = 1.0
		pm.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)], [0.0, 0.08, 0.7, 1.0])
		var p := _emit("spray", at + Stray.shift2(c, y), pm, _near_fade("steam", Vector2(0.09, 0.09)), 9, 1.7, maxf(r.size.x, r.size.y) * 0.5 + 34.0,
			AABB(Vector3(-ex - 3, -2, -ez - 3), Vector3(ex * 2 + 6, 6, ez * 2 + 6)))
		p.explosiveness = 0.9; p.randomness = 0.5
		made += 1

# ------------------------------------------------------------------ a small flock crosses the sky
func _bird_mesh() -> ArrayMesh: return bird_mesh()
static func bird_mesh() -> ArrayMesh:
	if _shared.has("bm"): return _shared["bm"]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector3(0, 0, 0.35), Vector3(-0.08, 0, -0.3), Vector3(0.08, 0, -0.3),
		Vector3(0, 0.02, 0.1), Vector3(-0.75, 0.05, -0.15), Vector3(0, 0.02, -0.12),
		Vector3(0, 0.02, 0.1), Vector3(0, 0.02, -0.12), Vector3(0.75, 0.05, -0.15)]
	for p in v: st.set_normal(Vector3.UP); st.add_vertex(p)
	var m := st.commit(); _shared["bm"] = m
	return m

const BIRD_SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 col : source_color = vec3(0.2, 0.19, 0.22);
void vertex() {
	float side = abs(VERTEX.x);
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX.y += sin(TIME * (8.0 + INSTANCE_CUSTOM.y * 3.0) + ph) * side * 0.8;
}
void fragment() { ALBEDO = col; }
"""

static var _bird_sh: Shader          # one for the session (warm500 draws it during loading)
static func bird_mat() -> ShaderMaterial:
	if _bird_sh == null: _bird_sh = Shader.new(); _bird_sh.code = BIRD_SHADER
	var mat := ShaderMaterial.new(); mat.shader = _bird_sh
	return mat

func _birds(dt: float) -> void:
	if _fly >= 0.0:
		_fly += dt
		_bird.position = _fly_from + _fly_vel * _fly + Vector3(0, sin(_fly * 0.6) * 0.8, 0)
		if _fly > 14.0:
			_fly = -1.0; _bird.visible = false; _bird_t = _rng.randf_range(50.0, 90.0)
		return
	_bird_t -= dt
	if _bird_t > 0.0: return
	var cam := get_viewport().get_camera_3d()
	var pl = Game.player if "player" in Game else null
	if cam == null or pl == null or _quiet():
		_bird_t = 6.0; return
	if _bird == null:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = _bird_mesh(); mm.instance_count = 5
		var mat := bird_mat()
		_bird = MultiMeshInstance3D.new(); _bird.multimesh = mm; _bird.material_override = mat; _bird.name = "Air150_birds"
		_bird.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bird.extra_cull_margin = 40.0
		Fix499.drawn(_bird)
		add_child(_bird)
	var fwd := -cam.global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var dir := right * (1.0 if _rng.randf() < 0.5 else -1.0)
	var pp: Vector3 = pl.global_position
	var h := 15.0 + _rng.randf() * 7.0
	_fly_from = Vector3(pp.x, pp.y + h, pp.z) + fwd * 55.0 - dir * 50.0
	_fly_vel = dir * 7.0 + Vector3(0, 0.15, 0)
	_fly = 0.0; stats.flights += 1
	_fly_n = 1 if _rng.randf() < 0.3 else _rng.randi_range(3, 5)
	var mm: MultiMesh = _bird.multimesh
	var basis := Basis.looking_at(-dir, Vector3.UP)
	for i in 5:
		var k := mini(i, _fly_n - 1)
		var slot := Vector3(-dir.x, 0, -dir.z) * (absf(float(k) - 0.0) * 2.2 + float(k % 2) * 1.0) + Vector3(0, -0.4 * k, 0) + right * (float(k % 3) - 1.0) * 1.6
		var sc := 1.7 * _rng.randf_range(0.85, 1.15)
		if i >= _fly_n: sc = 0.0
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * sc), slot))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0, 0))
	_bird.position = _fly_from; _bird.visible = true
