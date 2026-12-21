extends Node
## atmos495 (2026-12-21, environment and atmosphere round 8): the far view, what the player sees looking OUT and UP from
## the story route and free roam. Survey stills (atmos495_shots.gd, report /mnt/project-files/manager/atmos495/report.md)
## found the outward views full (sky49 rings, SkyWorld towers and districts, env402 roofs, traffic, cloud sea, sky429's
## drift) and the emptiest views were the ones looking up (bare blue between the dome's horizon banks) and the far
## districts, which had roofs and chimneys but nothing living. Built here, all reusing what the level already has:
##   high    a slow train of high cumulus puffs overhead (60-90 m over the decks, 70-420 m out), drawn with SkyWorld's
##           own puff material (docks/sky.gd PUFF as sky429 patched it: soft edges, depth fade, sway), one MultiMesh.
##           They really drift: downwind at 1.1-1.9 m/s on wind225's direction, fading in and out over the ends of their
##           run so a puff never pops (alpha in the instance colour, 10 Hz).
##   smoke   thin chimney smoke rising from env402's far district roofs (the chimneys env402 built, read back from its
##           batch), a soft column leaning downwind: soft alpha quads, nothing additive, fogged like the districts.
##   birds   far flocks wheeling over the floating districts and the cloud sea (SkyWorld's gull mesh and flapping shader,
##           2.2x size so they read as specks at 150-300 m), one MultiMesh a flock.
## Nothing collides, no lights, no new shaders (the puff and bird shaders are SkyWorld's), no additive particles, no
## instance uniforms; grade / tonemap / glow / fog / Vesk's rim untouched; signs untouched. Everything is distance-gated
## (hidden and not updated past its range) and seeded. PC only: phones build nothing.
## `--no-atmos495` = off; `--no-atmos495-<high|smoke|birds>`; `--atmos495-log` = census.
const Device := preload("res://scripts/device.gd")
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const PUFF_SIG := "// camera-facing billboard that keeps the instance scale"
const MID := Vector3(25, 0, -5)            # the middle of the islands (docks/sky.gd rings are centred here)

var L
var log_on := OS.get_cmdline_user_args().has("--atmos495-log")
var stats := { high = 0, smoke = 0, birds = 0, flocks = 0 }

# high puffs
var _hmm: MultiMesh
var _hi: Array = []          # { p0: Vector3, s: Vector2, a: float, u: float, v: float, span: float }
var _wind := Vector3(0, 0, 1)
var _ht := 0.0
# far flocks
var _flocks: Array = []      # { node, c, r: Vector2, h, w, ph }
var _plumes: Array = []      # CPUParticles3D
var _gate := 0.0
var _high_mi: MultiMeshInstance3D
var shown := true            # (dev) atmos495_shots.gd hides it all for the paired 'before' still

## (dev) show or hide everything atmos495 built, for paired stills in one run
func set_shown(v: bool) -> void:
	shown = v
	if _high_mi: _high_mi.visible = v
	for f in _flocks: (f.node as Node3D).visible = v
	for e in _plumes: (e as Node3D).visible = v and (e as CPUParticles3D).emitting

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-atmos495") and not Device.phone()

static func part(p: String) -> bool:
	return on() and not OS.get_cmdline_user_args().has("--no-atmos495-" + p)

func _ready() -> void:
	if not on():
		queue_free(); return
	process_priority = 230
	set_process(false)
	_build.call_deferred()

func _build() -> void:
	for i in 14:                     # after env402 (its district roofs) and sky429 (the puff patch)
		if not await F.frame(self, true): return
	var sw := (L as Node).find_child("SkyWorld", false, false) as Node3D
	if sw == null:
		if log_on: print("[atmos495] no SkyWorld: nothing built")
		return
	var w2: Vector2 = W225.dir()
	_wind = Vector3(w2.x, 0, w2.y).normalized()
	if part("high"): _build_high(sw)
	if part("smoke"): _build_smoke(sw)
	if part("birds"): _build_birds(sw)
	if log_on: print("[atmos495] built ", stats)
	set_process(true)

# ------------------------------------------------------------------ high: puffs drifting overhead
func _puff_mat(sw: Node3D) -> Material:
	for c in sw.get_children():
		if c is MultiMeshInstance3D:
			var m = (c as MultiMeshInstance3D).material_override
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains(PUFF_SIG): return m
	return null

const HIGH_N := 34
const HIGH_SPAN := 900.0      # the length of a puff's run downwind (m); it fades over the first and last 18 %

func _build_high(sw: Node3D) -> void:
	var m := _puff_mat(sw)
	if m == null:
		if log_on: print("[atmos495] high: no puff material, skipped")
		return
	var rng := RandomNumberGenerator.new(); rng.seed = 495001
	var side := Vector3.UP.cross(_wind).normalized()
	_hmm = MultiMesh.new(); _hmm.transform_format = MultiMesh.TRANSFORM_3D; _hmm.use_colors = true; _hmm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); _hmm.mesh = q
	_hmm.instance_count = HIGH_N
	var k := 0
	while k < HIGH_N:
		# a lane across the islands (sideways offset) and a start along the run
		var off := rng.randf_range(-420.0, 420.0)
		var u := rng.randf()
		var p0 := MID + side * off - _wind * (HIGH_SPAN * 0.5)
		var pm := p0 + _wind * (HIGH_SPAN * u)
		if Vector2(pm.x - MID.x, pm.z - MID.z).length() < 70.0 and absf(off) < 70.0: continue   # not straight over the middle at start
		var sc := rng.randf_range(38.0, 70.0)
		var h := { p0 = p0 + Vector3(0, rng.randf_range(62.0, 92.0), 0), s = Vector2(sc, sc * rng.randf_range(0.45, 0.6)),
			a = rng.randf_range(0.42, 0.62), u = u, v = rng.randf_range(1.1, 1.9) / HIGH_SPAN }
		_hi.append(h)
		_hmm.set_instance_custom_data(k, Color(rng.randf(), 0, 0, 0))
		k += 1
	_place_high()
	var mi := MultiMeshInstance3D.new(); mi.name = "Atmos495High"; mi.multimesh = _hmm; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 120.0
	sw.add_child(mi)
	_high_mi = mi
	stats.high = HIGH_N

func _place_high() -> void:
	for i in _hi.size():
		var h: Dictionary = _hi[i]
		var u: float = h.u
		var p: Vector3 = (h.p0 as Vector3) + _wind * (HIGH_SPAN * u)
		var s: Vector2 = h.s
		_hmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s.x, s.y, 1.0)), p))
		var f := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))
		_hmm.set_instance_color(i, Color(1, 1, 1, float(h.a) * f))

# ------------------------------------------------------------------ smoke: far district chimneys
const CHIM_COL := Color(0.55, 0.36, 0.3)
const MAX_PLUMES := 9

## env402's district chimney tops (world), read back from its colour batch: instances of the chimney paint, 0.7 m square
static func chimneys(sw: Node3D) -> Array:
	var out: Array = []
	var host := sw.find_child("Env402_sky", false, false)
	if host == null: return out
	for c in host.get_children():
		if not (c is MultiMeshInstance3D): continue
		var mm := (c as MultiMeshInstance3D).multimesh
		if mm == null or not mm.use_colors: continue
		for i in mm.instance_count:
			var col := mm.get_instance_color(i)
			if absf(col.r - CHIM_COL.r) > 0.01 or absf(col.g - CHIM_COL.g) > 0.01 or absf(col.b - CHIM_COL.b) > 0.01: continue
			var t := mm.get_instance_transform(i)
			if absf(t.basis.x.length() - 0.7) > 0.02 or absf(t.basis.z.length() - 0.7) > 0.02: continue
			out.append((c as Node3D).global_transform * (t.origin + t.basis.y * 0.5))
	return out

static func far_plume(pos: Vector3, i: int, wind: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = "Atmos495Smoke%d" % i
	var q := QuadMesh.new(); q.size = Vector2(2.2, 3.0); p.mesh = q
	p.material_override = A4.wisp_mat()
	p.local_coords = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos; p.seed = 4950 + i
	p.amount = 16; p.lifetime = 16.0; p.preprocess = 16.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP; p.spread = 6.0
	p.initial_velocity_min = 1.6; p.initial_velocity_max = 2.2
	p.gravity = wind * 0.32 + Vector3(0, 0.04, 0)
	p.damping_min = 0.08; p.damping_max = 0.16
	p.angle_min = -180.0; p.angle_max = 180.0; p.angular_velocity_min = -8.0; p.angular_velocity_max = 8.0
	var sc := Curve.new(); sc.max_value = 5.0; sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(0.35, 1.6)); sc.add_point(Vector2(1, 4.2)); p.scale_amount_curve = sc
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.07, 0.45, 1.0])
	var c := Color(0.9, 0.88, 0.86)
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.55), Color(c, 0.3), Color(c, 0.0)])
	p.color_ramp = g
	p.emitting = true
	return p

func _build_smoke(sw: Node3D) -> void:
	var tops := chimneys(sw)
	if tops.is_empty():
		if log_on: print("[atmos495] smoke: no district chimneys found (env402 sky off?)")
		return
	tops.sort_custom(func(a, b): return a.x * 1000.0 + a.z < b.x * 1000.0 + b.z)
	# one or two a district: group by the nearest district centre (60 m), seeded pick
	var rng := RandomNumberGenerator.new(); rng.seed = 495002
	var groups := {}
	for t in tops:
		var key := "%d_%d" % [int(round(t.x / 60.0)), int(round(t.z / 60.0))]
		if not groups.has(key): groups[key] = []
		groups[key].append(t)
	var keys := groups.keys(); keys.sort()
	var i := 0
	for k in keys:
		var g: Array = groups[k]
		var n := mini(g.size(), 1 + int(rng.randf() < 0.4))
		for j in n:
			if i >= MAX_PLUMES: break
			var t: Vector3 = g[rng.randi() % g.size()]
			g.erase(t)
			var e := far_plume(t + Vector3(0, 0.2, 0), i, _wind)
			sw.add_child(e)
			_plumes.append(e)
			if log_on: print("[atmos495] smoke at ", t.snapped(Vector3.ONE * 0.1))
			i += 1
	stats.smoke = _plumes.size()

# ------------------------------------------------------------------ birds: far flocks
## [centre, radii, height wobble, angular speed, count]: over the far districts and the cloud sea between them
const FLOCKS := [[Vector3(190, 40, 30), Vector2(55, 38), 6.0, 0.045, 11], [Vector3(-140, 46, -120), Vector2(48, 60), 5.0, -0.04, 9],
	[Vector3(90, 52, -200), Vector2(70, 45), 7.0, 0.035, 13], [Vector3(-175, 30, 80), Vector2(40, 52), 5.0, -0.05, 8],
	[Vector3(40, 22, 190), Vector2(60, 40), 4.0, 0.05, 10]]
const BIRD_SCALE := 2.2

func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector3(0, 0, 0.35), Vector3(-0.08, 0, -0.3), Vector3(0.08, 0, -0.3),
		Vector3(0, 0.02, 0.1), Vector3(-0.75, 0.05, -0.15), Vector3(0, 0.02, -0.12),
		Vector3(0, 0.02, 0.1), Vector3(0, 0.02, -0.12), Vector3(0.75, 0.05, -0.15)]   # docks/sky.gd's gull
	for p in v: st.set_normal(Vector3.UP); st.add_vertex(p)
	return st.commit()

func _bird_mat(sw: Node3D) -> Material:
	for c in sw.get_children():
		for g in c.get_children():
			if g is MultiMeshInstance3D:
				var m = (g as MultiMeshInstance3D).material_override
				if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("float sp = 9.0 + INSTANCE_CUSTOM.y * 4.0;"): return m
	return null

func _build_birds(sw: Node3D) -> void:
	var mat := _bird_mat(sw)
	if mat == null:
		if log_on: print("[atmos495] birds: no SkyWorld bird material, skipped")
		return
	var mesh := _bird_mesh()
	var rng := RandomNumberGenerator.new(); rng.seed = 495003
	for f in FLOCKS:
		var n := Node3D.new(); n.name = "Atmos495Flock"; sw.add_child(n)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh
		mm.instance_count = int(f[4])
		for k in mm.instance_count:
			var o := Vector3(rng.randf_range(-9, 9), rng.randf_range(-2.5, 2.5), rng.randf_range(-9, 9) - k * 0.8)
			var s := rng.randf_range(0.85, 1.2) * BIRD_SCALE
			mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * s), o))
			mm.set_instance_custom_data(k, Color(rng.randf(), rng.randf(), 0, 0))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		_flocks.append({ node = n, c = f[0], r = f[1], h = f[2], w = f[3], ph = rng.randf() * TAU })
		stats.birds += mm.instance_count
	stats.flocks = _flocks.size()

# ------------------------------------------------------------------ per frame
const GATE := 900.0            # flocks and plumes past this from the camera are hidden and not updated

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var t := Time.get_ticks_msec() * 0.001
	for f in _flocks:
		var c: Vector3 = f.c
		var nd: Node3D = f.node
		var vis := shown and cp.distance_to(c) < GATE
		if nd.visible != vis: nd.visible = vis
		if not vis: continue
		var a: float = t * float(f.w) + float(f.ph)
		var r: Vector2 = f.r
		var p := c + Vector3(cos(a) * r.x, sin(a * 2.0) * float(f.h), sin(a) * r.y)
		var a2 := a + 0.05 * signf(float(f.w))
		var p2 := c + Vector3(cos(a2) * r.x, sin(a2 * 2.0) * float(f.h), sin(a2) * r.y)
		nd.position = p
		var fw := p2 - p
		nd.rotation.y = atan2(fw.x, fw.z)
	_ht += dt
	if _ht >= 0.1 and _hmm != null:
		for h in _hi:
			h.u = fposmod(float(h.u) + float(h.v) * _ht, 1.0)
		_place_high()
		_ht = 0.0
	_gate -= dt
	if _gate <= 0.0:
		_gate = 0.5
		for e in _plumes:
			var on_ := cp.distance_to((e as Node3D).global_position) < GATE
			if (e as CPUParticles3D).emitting != on_:
				(e as CPUParticles3D).emitting = on_
			(e as Node3D).visible = on_ and shown
