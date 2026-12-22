extends Node3D
## vfx76: ambient environment effects for level 1 (built by areas/zzzzz_vfx76.gd). Only what the earlier passes left out:
##   steam puffing out of vent stacks and from pipe corners, wisps of smoke from chimneys, exhaust and a faint heat
##   shimmer over generators, welding sparks at workbenches, dust motes drifting in the sun shafts look64/look68 laid,
##   leaves and petals tumbling down in the Terrace and Gardens, sea mist rising off the pier edges, and slow cloud
##   wisps sliding past the Mast and the sky routes. (Existing: yard smoke columns, garden mist/pollen/ash, depot steam,
##   footstep dust, combat fx, the cloud sea, sky bird flocks and gull flocks, so no new birds or shafts here.)
## Props are found by name at build time (vent_stack, chimney, generator, workbench, pipe_corner); anything already
## within 3 m of an existing particle emitter is skipped. All emitters are small GPUParticles3D sharing one process
## material and one draw mesh per kind; a 3 Hz sweep puts the ones far from Vesk to sleep. Phones get fewer emitters, fewer
## particles and no shimmer or motes. No lights, no instance uniforms. Everything goes quiet while a boss fight runs.
## Flags: --no-vfx76, --vfx76-stats (prints counts and positions), --vfx76-shots=<prefix> --vfx76-cam=name,_,_,_,tx,ty,tz,px,py,pz.

const Device := preload("res://scripts/device.gd")
const L64 := preload("res://scripts/level/look64/look64.gd")
const L68 := preload("res://scripts/level/look68/look68.gd")
const Stray := preload("res://scripts/level/stray510/stray510.gd")

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-vfx76")

var L: Node3D
var em: Array = []                     # { p: GPUParticles3D, pos: Vector3, r: float, kind: String, on: bool }
var stats := { steam = 0, pipe = 0, smoke = 0, exhaust = 0, shimmer = 0, spark = 0, mote = 0, leaf = 0, mist = 0, cloud = 0, skipped = 0, active = 0 }
var _phone := false
var _t := 0.0
var _boss := false
var _rng := RandomNumberGenerator.new()
var _taken: Array = []                 # positions of emitters that already exist

static var _tex := {}
static var _mats := {}
static var _meshes := {}

func _ready() -> void:
	_phone = Device.phone()
	_rng.seed = 7676
	if L == null: L = get_parent()
	for p in L.find_children("*", "GPUParticles3D", true, false): _taken.append((p as Node3D).global_position)
	for p in L.find_children("*", "CPUParticles3D", true, false): _taken.append((p as Node3D).global_position)
	_props()
	_motes()
	_leaves()
	_mist()
	_clouds()
	const Faint := preload("res://scripts/level/faint517/faint517.gd")
	if Faint.wanted(): Faint.apply(em)
	Game.boss_started.connect(func(_n): _boss = true; _sweep(true))
	Game.boss_defeated.connect(func(_n): _boss = false)
	if OS.get_cmdline_user_args().has("--vfx76-stats"):
		for e in em: print("[vfx76] %s at %s" % [e.kind, e.pos.snapped(Vector3.ONE * 0.1)])
		print("[vfx76] islands: ", L.islands.keys())

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.33: return
	_t = 0.0
	_sweep(false)

func _sweep(force_off: bool) -> void:
	var pl = Game.player if "player" in Game else null
	if pl == null: return
	var pp: Vector3 = pl.global_position
	var n := 0
	for e in em:
		var want: bool = not force_off and not _boss and pp.distance_squared_to(e.pos) < (e.r * e.r if not e.on else e.r * e.r * 1.44)
		if want != e.on:
			e.on = want
			e.p.emitting = want; e.p.visible = want or preload("res://scripts/level/smoke383/smoke383.gd").linger(e.p)   # smoke383: puffs finish fading before it hides
		if want: n += 1
	stats.active = n
	if OS.get_cmdline_user_args().has("--vfx76-stats") and Engine.get_process_frames() % 300 < 20: print("[vfx76] ", stats)

# ------------------------------------------------------------------ shared resources
static func soft() -> Texture2D:
	if _tex.has("soft"): return _tex["soft"]
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.width = 32; g.height = 32
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0]); gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	g.gradient = gr; _tex["soft"] = g
	return g

## a 16 px leaf: pointed ellipse with a darker midrib (tinted by the particle colour)
static func leaf_tex() -> Texture2D:
	if _tex.has("leaf"): return _tex["leaf"]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var u := (x - 7.5) / 7.5; var v := (y - 7.5) / 4.2
			var inside := u * u * 0.8 + v * v < 1.0 - absf(u) * 0.2
			var rib := absf(y - 7.5) < 0.6
			img.set_pixel(x, y, Color(0.8, 0.8, 0.8, 1) if inside and rib else (Color(1, 1, 1, 1) if inside else Color(1, 1, 1, 0)))
	var t := ImageTexture.create_from_image(img); _tex["leaf"] = t
	return t

static func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_texture = soft()
	m.billboard_keep_scale = true
	match key:
		"steam": m.albedo_color = Color(1.0, 1.0, 1.0)
		"smoke": m.albedo_color = Color(0.82, 0.8, 0.78)
		"exhaust": m.albedo_color = Color(0.5, 0.48, 0.47)
		"shimmer":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(1.0, 0.9, 0.75)
		"spark":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(2.6, 1.7, 0.7)
		"mote":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(2.2, 1.8, 1.1)
		"leaf":
			m.albedo_texture = leaf_tex(); m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"mist": m.albedo_color = Color(0.95, 0.99, 1.05)
		"cloud":
			m.albedo_color = Color(1.0, 1.0, 1.02)
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 4.0; m.distance_fade_max_distance = 12.0
	_mats[key] = m
	return m

static func _quad(key: String, size: Vector2) -> QuadMesh:
	var k := "%s%s" % [key, size]
	if _meshes.has(k): return _meshes[k]
	var q := QuadMesh.new(); q.size = size; q.material = _mat(key)
	_meshes[k] = q
	return q

static func _ramp(cols: Array, offs: Array) -> GradientTexture1D:
	var g := Gradient.new(); g.offsets = PackedFloat32Array(offs); g.colors = PackedColorArray(cols)
	var t := GradientTexture1D.new(); t.gradient = g
	return t

static func _curve(a: float, b: float) -> CurveTexture:
	var c := Curve.new(); c.add_point(Vector2(0, a)); c.add_point(Vector2(1, b))
	var t := CurveTexture.new(); t.curve = c
	return t

## one emitter: `pm` and the draw mesh are shared per kind; position, amount and phase differ
func _emit(kind: String, pos: Vector3, pm: ParticleProcessMaterial, mesh: Mesh, amount: int, life: float, reach: float, box := AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.name = "Vfx76_" + kind
	p.amount = amount; p.lifetime = life; p.process_material = pm; p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = box; p.local_coords = false
	p.preprocess = life * _rng.randf_range(0.5, 1.0)
	p.speed_scale = _rng.randf_range(0.85, 1.15)
	p.position = pos; p.visible = false; p.emitting = false
	add_child(p)
	em.append({ p = p, pos = pos, r = reach * (0.7 if _phone else 1.0), kind = kind, on = false })
	if stats.has(kind): stats[kind] += 1
	return p

func _free_spot(pos: Vector3) -> bool:
	for q: Vector3 in _taken:
		if Vector2(q.x - pos.x, q.z - pos.z).length() < 3.0 and absf(q.y - pos.y) < 6.0:
			stats.skipped += 1
			return false
	_taken.append(pos)
	return true

func _pm_steam() -> ParticleProcessMaterial:
	if _mats.has("pm_steam"): return _mats["pm_steam"]
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.1, 1, 0); pm.spread = 14.0; pm.initial_velocity_min = 1.6; pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0.5, 0.15, 0.1); pm.damping_min = 0.5; pm.damping_max = 1.0
	pm.scale_min = 0.7; pm.scale_max = 1.2; pm.scale_curve = _curve(0.4, 2.4)
	pm.angle_min = 0; pm.angle_max = 360
	pm.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)], [0.0, 0.18, 1.0])
	_mats["pm_steam"] = pm
	return pm

# ------------------------------------------------------------------ props found in the level
func _by_name(pat: String) -> Array:
	var out: Array = []
	for n in L.find_children(pat, "Node3D", true, false):
		if n.get_parent() and String(n.get_parent().name).begins_with(pat.trim_suffix("*")): continue
		if n is GPUParticles3D or n is MeshInstance3D: continue
		out.append(n)
	return out

func _props() -> void:
	var cap := 4 if _phone else 12
	var steam := _pm_steam()
	var n := 0
	for v in _by_name("vent_stack*"):
		if n >= cap: break
		var top: Vector3 = (v as Node3D).global_position + Vector3(0, 3.0 * (v as Node3D).scale.y, 0)
		if not _free_spot(top): continue
		var p := _emit("steam", top + Stray.shift(top), steam, _quad("steam", Vector2(0.7, 0.7)), 6 if _phone else 9, 2.4, 40.0)
		p.explosiveness = 0.55; n += 1                 # pulses: a puff every second or so, not a constant jet
	# a hissing joint at some pipe corners
	n = 0
	var leak := ParticleProcessMaterial.new()
	leak.direction = Vector3(1, 0.4, 0); leak.spread = 25.0; leak.initial_velocity_min = 1.0; leak.initial_velocity_max = 1.8
	leak.gravity = Vector3(0, 0.3, 0); leak.scale_min = 0.5; leak.scale_max = 0.9; leak.scale_curve = _curve(0.4, 2.0); leak.angle_max = 360
	leak.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)], [0.0, 0.2, 1.0])
	for v in _by_name("pipe_corner*"):
		if n >= (2 if _phone else 5): break
		var at: Vector3 = (v as Node3D).global_position + Vector3(0, 0.45 * (v as Node3D).scale.y, 0)
		if not _free_spot(at): continue
		var p := _emit("pipe", at + Stray.shift(at), leak, _quad("steam", Vector2(0.4, 0.4)), 6, 1.6, 32.0, AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4)))
		p.explosiveness = 0.8; n += 1
		stats.pipe += 0
	# chimneys: thin, slow, warm-grey wisps leaning with the wind
	var wisp := ParticleProcessMaterial.new()
	wisp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; wisp.emission_sphere_radius = 0.18
	wisp.direction = Vector3(0.15, 1, 0); wisp.spread = 8.0; wisp.initial_velocity_min = 0.7; wisp.initial_velocity_max = 1.1
	wisp.gravity = Vector3(0.5, 0.05, 0.15); wisp.damping_min = 0.1; wisp.damping_max = 0.25
	wisp.turbulence_enabled = true; wisp.turbulence_noise_strength = 0.5; wisp.turbulence_noise_scale = 3.0
	wisp.turbulence_influence_min = 0.03; wisp.turbulence_influence_max = 0.07
	wisp.scale_min = 0.6; wisp.scale_max = 1.0; wisp.scale_curve = _curve(0.5, 2.8); wisp.angle_max = 360
	wisp.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0)], [0.0, 0.15, 1.0])
	n = 0
	for v in _by_name("chimney*"):
		if n >= (3 if _phone else 8): break
		var top: Vector3 = (v as Node3D).global_position + Vector3(0, 3.1 * (v as Node3D).scale.y, 0)
		if not _free_spot(top): continue
		_emit("smoke", top + Stray.shift(top), wisp, _quad("smoke", Vector2(0.8, 0.8)), 5 if _phone else 8, 5.5, 45.0, AABB(Vector3(-4, -1, -4), Vector3(8, 12, 8)))
		n += 1
	# generators: a dark puff of exhaust, and (not on phones) shimmering warm air above them
	var ex := ParticleProcessMaterial.new()
	ex.direction = Vector3(0, 1, 0); ex.spread = 18.0; ex.initial_velocity_min = 0.9; ex.initial_velocity_max = 1.5
	ex.gravity = Vector3(0.3, 0.1, 0); ex.scale_min = 0.5; ex.scale_max = 0.8; ex.scale_curve = _curve(0.5, 2.2); ex.angle_max = 360
	ex.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)], [0.0, 0.12, 1.0])
	var sh := ParticleProcessMaterial.new()
	sh.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; sh.emission_box_extents = Vector3(0.7, 0.05, 0.5)
	sh.direction = Vector3(0, 1, 0); sh.spread = 4.0; sh.initial_velocity_min = 0.8; sh.initial_velocity_max = 1.2
	sh.gravity = Vector3.ZERO; sh.turbulence_enabled = true; sh.turbulence_noise_strength = 1.0; sh.turbulence_noise_scale = 2.0
	sh.turbulence_influence_min = 0.05; sh.turbulence_influence_max = 0.12
	sh.scale_min = 0.8; sh.scale_max = 1.2; sh.scale_curve = _curve(0.6, 1.3)
	sh.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0)], [0.0, 0.35, 1.0])
	n = 0
	for v in _by_name("generator*"):
		if n >= (2 if _phone else 6): break
		var g := v as Node3D
		var top: Vector3 = g.global_position + Vector3(0, 1.7 * g.scale.y, 0)
		if not _free_spot(top): continue
		_emit("exhaust", top + Stray.shift(top) + g.global_transform.basis * Vector3(0.6, 0, 0.3), ex, _quad("exhaust", Vector2(0.5, 0.5)), 4, 2.0, 32.0, AABB(Vector3(-2, -1, -2), Vector3(4, 6, 4)))
		if not _phone:
			_emit("shimmer", g.global_position + Stray.shift(top) + Vector3(0, 1.8 * g.scale.y, 0), sh, _quad("shimmer", Vector2(1.1, 1.9)), 6, 2.2, 28.0, AABB(Vector3(-2, -1, -2), Vector3(4, 6, 4)))
		n += 1
	# workbenches: a shower of welding sparks every few seconds
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; sp.emission_sphere_radius = 0.08
	sp.direction = Vector3(0, 1, 0); sp.spread = 75.0; sp.initial_velocity_min = 1.6; sp.initial_velocity_max = 3.4
	sp.gravity = Vector3(0, -9.0, 0); sp.scale_min = 0.45; sp.scale_max = 0.9
	sp.color_ramp = _ramp([Color(1, 1, 1, 1), Color(1, 0.7, 0.3, 1), Color(1, 0.5, 0.2, 0), Color(1, 0.5, 0.2, 0)], [0.0, 0.1, 0.22, 1.0])
	n = 0
	for v in _by_name("workbench*"):
		if n >= (2 if _phone else 6): break
		var at: Vector3 = (v as Node3D).global_position + Vector3(0, 1.05 * (v as Node3D).scale.y, 0)
		if not _free_spot(at): continue
		var p := _emit("spark", at + Stray.shift(at), sp, _quad("spark", Vector2(0.07, 0.07)), 9 if _phone else 14, 3.2 + _rng.randf() * 1.5, 26.0, AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4)))
		p.explosiveness = 0.98; n += 1

# ------------------------------------------------------------------ dust motes in the sun shafts look64 / look68 laid
func _motes() -> void:
	if _phone: return
	var spots: Array = []
	for lk in [L64, L68]:
		if preload("res://scripts/level/reload410/reload410.gd").ON and not (is_instance_valid(lk._root) and L.is_ancestor_of(lk._root)): continue   # reload410: their list is an old level's (they build after this one)
		if lk._placed.has("shaft"): spots.append_array(lk._placed["shaft"])
	# where the shafts did not land (they need a shaded gap), drifting dust hangs in the open sunlit air over the yards and docks
	for nm in ["junkyard", "plaza", "pier_a", "yard_row"]:
		if L.islands.has(nm):
			var r: Rect2 = L.islands[nm]; var c := r.get_center()
			var s0 := Vector3(c.x, L.heights.get(nm, 0.0), c.y); spots.append(s0 + Stray.shift(s0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(7.0, 2.5, 7.0)
	pm.direction = Vector3(0.3, -0.2, 0.1); pm.spread = 180.0; pm.initial_velocity_min = 0.04; pm.initial_velocity_max = 0.2
	pm.gravity = Vector3(0.02, -0.04, 0.01)
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.5; pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.02; pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.6; pm.scale_max = 1.3
	pm.color_ramp = _ramp([Color(1, 0.9, 0.6, 0), Color(1, 0.9, 0.6, 0.6), Color(1, 0.85, 0.5, 0.5), Color(1, 0.8, 0.5, 0)], [0.0, 0.3, 0.7, 1.0])
	var n := 0
	for s: Vector3 in spots:
		if n >= 9: break
		_emit("mote", s + Vector3(0, 3.0, 0), pm, _quad("mote", Vector2(0.05, 0.05)), 40, 7.0, 45.0, AABB(Vector3(-9, -5, -9), Vector3(18, 10, 18)))
		n += 1

# ------------------------------------------------------------------ leaves and petals (Terrace, Gardens)
func _leaves() -> void:
	var warm := _ramp([Color(0.95, 0.62, 0.2), Color(0.8, 0.85, 0.3), Color(0.95, 0.5, 0.35), Color(1.0, 0.72, 0.8)], [0.0, 0.35, 0.7, 1.0])
	var green := _ramp([Color(0.55, 0.8, 0.3), Color(0.85, 0.8, 0.3), Color(0.4, 0.7, 0.35)], [0.0, 0.5, 1.0])
	# [island, ramp, count, area shrink]
	var areas := [["terrace", warm, 14, 0.8], ["tier2", warm, 8, 0.7], ["tier3", warm, 6, 0.7],
		["G1", green, 14, 1.0, Vector3(-62, 8.8, -6), Vector2(26, 22)], ["G2", green, 12, 1.0, Vector3(-72, 8.8, -43), Vector2(24, 18)],
		["G3", green, 12, 1.0, Vector3(-68, 8.8, -63), Vector2(26, 16)]]
	for a in areas:
		var r: Rect2; var y: float; var c: Vector2; var o := Vector3.ZERO
		if a.size() > 4:
			c = Vector2(a[4].x, a[4].z); y = a[4].y; r = Rect2(c - a[5] * 0.5, a[5])
		else:
			if not L.islands.has(a[0]): continue
			r = L.islands[a[0]]; y = L.heights.get(a[0], 0.0); c = r.get_center(); o = Stray.shift2(c, y)
		var ext := Vector3(minf(r.size.x * 0.5 * float(a[3]), 11.0), 0.2, minf(r.size.y * 0.5 * float(a[3]), 11.0))
		var big: bool = a[0] != "tier2" and a[0] != "tier3"
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = ext
		pm.direction = Vector3(1, -0.3, 0.3); pm.spread = 35.0; pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 0.6
		pm.gravity = Vector3(0.18, -0.55, 0.06); pm.damping_min = 0.2; pm.damping_max = 0.5
		pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.0; pm.turbulence_noise_scale = 3.5
		pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.12
		pm.angle_min = 0; pm.angle_max = 360; pm.angular_velocity_min = -140; pm.angular_velocity_max = 140
		pm.scale_min = 0.8; pm.scale_max = 1.5
		pm.color_initial_ramp = a[1]
		pm.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.08, 0.85, 1.0])
		var cnt := Device.scale(int(a[2]), 3)
		var p := _emit("leaf", Vector3(c.x, y + 6.0, c.y) + o, pm, _quad("leaf", Vector2(0.3, 0.18)), cnt, 9.0, maxf(r.size.x, r.size.y) * 0.5 + 38.0,
			AABB(-ext - Vector3(4, 12, 4), ext * 2.0 + Vector3(8, 14, 8)))
		if not big and _phone: p.amount = 3

# ------------------------------------------------------------------ sea mist off the pier edges
func _mist() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(0.1, 0.2, 0.1)
	pm.direction = Vector3(0, 1, 0); pm.spread = 30.0; pm.initial_velocity_min = 0.5; pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0.25, 0.1, 0.1); pm.damping_min = 0.2; pm.damping_max = 0.5
	pm.scale_min = 1.0; pm.scale_max = 1.6; pm.scale_curve = _curve(0.6, 2.2); pm.angle_max = 360
	pm.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)], [0.0, 0.25, 1.0])
	var names := ["pier_a", "pier_b", "pier_c", "pier_d", "berth", "depot"]
	var made := 0
	for nm in names:
		if not L.islands.has(nm): continue
		if _phone and made >= 3: break
		var r: Rect2 = L.islands[nm]; var y: float = L.heights.get(nm, 0.0)
		var c := r.get_center()
		# the outward long edge (away from the plaza's middle, which is near the origin)
		var out := Vector2(c.x, c.y).normalized() if c.length() > 1.0 else Vector2.RIGHT
		var ex: float; var ez: float; var at: Vector3
		if absf(out.x) * r.size.y > absf(out.y) * r.size.x:
			at = Vector3(c.x + signf(out.x) * (r.size.x * 0.5 + 0.2), y - 0.7, c.y); ex = 0.2; ez = r.size.y * 0.42
		else:
			at = Vector3(c.x, y - 0.7, c.y + signf(out.y) * (r.size.y * 0.5 + 0.2)); ex = r.size.x * 0.42; ez = 0.2
		var m := pm.duplicate() as ParticleProcessMaterial
		m.emission_box_extents = Vector3(ex, 0.2, ez)
		_emit("mist", at + Stray.shift2(c, y), m, _quad("mist", Vector2(1.5, 1.5)), 8 if _phone else 14, 3.4, maxf(r.size.x, r.size.y) * 0.5 + 40.0,
			AABB(Vector3(-ex - 3, -3, -ez - 3), Vector3(ex * 2 + 6, 8, ez * 2 + 6)))
		made += 1

# ------------------------------------------------------------------ cloud wisps sliding past the Mast and the sky routes
func _clouds() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(18, 7, 30)
	pm.direction = Vector3(1, 0, 0.25); pm.spread = 6.0; pm.initial_velocity_min = 2.4; pm.initial_velocity_max = 4.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.9; pm.scale_max = 1.9; pm.scale_curve = _curve(0.8, 1.2); pm.angle_min = -6; pm.angle_max = 6
	pm.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)], [0.0, 0.25, 0.7, 1.0])
	# [island, centre offset]
	var spots := [["dish_deck", Vector3(-24, 4, 0)], ["gallery", Vector3(-26, 5, 4)], ["mast_cable_station", Vector3(-30, 6, 0)],
		["mast_landing", Vector3(-24, 4, 0)], ["gardens", Vector3(-28, 9, 0)]]
	var made := 0
	for s in spots:
		if not L.islands.has(s[0]): continue
		if made >= (2 if _phone else 5): break
		var c := (L.islands[s[0]] as Rect2).get_center()
		var y: float = L.heights.get(s[0], 0.0)
		var at := Vector3(c.x, y, c.y) + (s[1] as Vector3)
		var p := _emit("cloud", at + Stray.shift2(c, y), pm, _quad("cloud", Vector2(9.0, 3.2)), 5 if _phone else 8, 16.0, 120.0,
			AABB(Vector3(-70, -14, -40), Vector3(140, 28, 80)))
		p.preprocess = 16.0
		made += 1
