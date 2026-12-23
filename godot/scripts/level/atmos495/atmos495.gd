extends Node
## atmos495 (2026-12-21, environment and atmosphere round 8): the far view, what the player sees looking OUT and UP from
## the story route and free roam. Survey stills (atmos495_shots.gd, report /mnt/project-files/manager/atmos495/report.md)
## found the outward views full (sky49 rings, SkyWorld towers and districts, env402 roofs, traffic, cloud sea, sky429's
## drift) and the emptiest views were the ones looking up (bare blue between the dome's horizon banks) and the far
## districts, which had roofs and chimneys but nothing living. Built here, all reusing what the level already has:
##   high    a slow train of high cumulus clouds overhead (18 clouds of 3-4 puffs, 115-170 m over the decks,
##           within 270 m of the islands' line downwind, so they cross the view looking up), drawn with
##           SkyWorld's own puff shader (docks/sky.gd PUFF as sky429 patched it: soft edges, depth fade, sway) in its own
##           copy of the material (brighter, sunlit tops), one MultiMesh. Faded out near the sun's disc (seen from the lens).
##           They really drift: downwind at 1.1-1.9 m/s on wind225's direction, fading in and out over the ends of their
##           run so a puff never pops (alpha in the instance colour, 10 Hz).
##   smoke   chimney smoke rising from env402's far district roofs (the chimneys env402 built, read back from its batch;
##           1-2 a district, on the side the islands see): a tall soft grey column (~75 m, so it clears the near islands'
##           skyline) leaning downwind; env402's wisp quads, alpha only, nothing additive, fogged like the districts.
##   birds   far flocks wheeling over the floating districts and the cloud sea (SkyWorld's gull mesh and flapping shader,
##           2.2x size so they read as specks at 150-300 m), one MultiMesh a flock.
## Nothing collides, no lights, no new shaders (the puff and bird shaders are SkyWorld's), no additive particles, no
## instance uniforms; grade / tonemap / glow / fog / Vesk's rim untouched; signs untouched. Everything is distance-gated
## (hidden and not updated past its range) and seeded. PC only: phones build nothing.
## `--no-atmos495` = off; `--no-atmos495-<high|smoke|birds>`; `--atmos495-log` = census.
const Device := preload("res://scripts/device.gd")
const Fix499 := preload("res://scripts/level/fix499/fix499.gd")
const B588 := preload("res://scripts/level/flock588/flock588.gd")
## t859 (`--no-t859`): flock588 gave the SkyWorld birds a new shader, the search for the old one below found nothing and these
## flocks were left out without a word. They fly with flock588's bird now.
static func t859() -> bool: return B588.on() and not OS.get_cmdline_user_args().has("--no-t859")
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
var _hi: Array = []          # clouds: { p0: Vector3, u: run 0..1, v: run per s, a: alpha, puffs: [{ o, s, a, i }] }
var _wind := Vector3(0, 0, 1)   # SkyWorld frame
var _wind_w := Vector3(0, 0, 1) # world (the plumes simulate in world space)
var _ht := 0.0
# far flocks
# atmos497 (the city after the Crane Bot): `thin` 0..1 thins the far smoke; plumes go out one by one (seeded order) and the
# rest fade to a lighter column. 0 = as before (atmos495 alone never changes it).
var thin := 0.0
var _thin_set := 0.0
var _gone := {}              # plume index -> true: put out at once (a Continue on a finished save), hidden
const THIN_OUT := [4, 7, 1, 8, 2, 5]   # the order plumes go out in (the rest keep smoking, lighter)

## plume i still smokes at the current thinning
func plume_live(i: int) -> bool:
	var n_out := roundi(thin * minf(THIN_OUT.size(), _plumes.size() * 2.0 / 3.0))
	var r := THIN_OUT.find(i)
	return r < 0 or r >= n_out

func _plume_alpha(e: CPUParticles3D) -> void:
	var a := lerpf(1.0, 0.5, thin)
	var g := e.color_ramp
	var c := g.get_color(1)
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.5 * a), Color(c, 0.3 * a), Color(c, 0.0)])

## atmos497: thinned to v at once (Continue on a finished save): the plumes already out show no column at all
func snap_thin(v: float) -> void:
	thin = v
	_gone.clear()
	for i in _plumes.size():
		var e: CPUParticles3D = _plumes[i]
		if not plume_live(i): _gone[i] = true; e.emitting = false; e.visible = false
		elif not e.emitting: e.emitting = true; e.restart()   # (dev pair) back on at once: its 24 s preprocess fills the column
		_plume_alpha(e)
	_thin_set = thin

var _flocks: Array = []      # { node, c, r: Vector2, h, w, ph }
var _plumes: Array = []      # CPUParticles3D
var _gate := 0.0
var _high_mi: MultiMeshInstance3D
var _sw: Node3D              # SkyWorld: everything here lives in its frame (docks/sky.gd coordinates)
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
	_sw = sw
	if sw == null:
		if log_on: print("[atmos495] no SkyWorld: nothing built")
		return
	var w2: Vector2 = W225.dir()
	_wind_w = Vector3(w2.x, 0, w2.y).normalized()
	_wind = (sw.global_transform.basis.inverse() * Vector3(w2.x, 0, w2.y)).normalized()   # in SkyWorld's frame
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

const HIGH_CLOUDS := 18       # clouds, each 3-4 puffs
const HIGH_SPAN := 760.0      # the length of a cloud's run downwind (m); it fades over the first and last 18 %
const SUN_FADE := Vector2(14.0, 30.0)   # degrees from the sun: gone inside x, full outside y (a puff can't go silver-lit, so it
										# would read as a dark blot against the sun's glare)
var _sun_dir := Vector3.ZERO  # toward the sun (world)

func _build_high(sw: Node3D) -> void:
	var m0 := _puff_mat(sw)
	if m0 == null:
		if log_on: print("[atmos495] high: no puff material, skipped")
		return
	# the same shader (sky429's patched puff), its own uniforms: sunlit tops, pale undersides (high cloud, not fog banks)
	var m := m0.duplicate() as ShaderMaterial
	m.set_shader_parameter("lit", Color(1.0, 0.98, 0.94))
	m.set_shader_parameter("shade", Color(0.8, 0.84, 0.94))
	m.set_shader_parameter("opacity", 0.9)
	var sun = Game.main.get("sun") if Game.main else null
	if sun is DirectionalLight3D: _sun_dir = (sw.global_transform.basis.inverse() * (sun as DirectionalLight3D).global_transform.basis.z).normalized()
	var rng := RandomNumberGenerator.new(); rng.seed = 495001
	var side := Vector3.UP.cross(_wind).normalized()
	var puffs: Array = []
	var k := 0
	while k < HIGH_CLOUDS:
		# a lane across the islands (sideways offset) and a start along the run
		var off := rng.randf_range(-270.0, 270.0)
		var u := rng.randf()
		var p0 := MID + side * off - _wind * (HIGH_SPAN * 0.5) + Vector3(0, rng.randf_range(115.0, 170.0), 0)
		var sc := rng.randf_range(62.0, 105.0)
		var cl := { p0 = p0, u = u, v = rng.randf_range(1.1, 1.9) / HIGH_SPAN, a = rng.randf_range(0.5, 0.72), puffs = [] }
		for j in rng.randi_range(3, 4):
			var o := Vector3(rng.randf_range(-1, 1) * sc * 0.7, rng.randf_range(-0.1, 0.25) * sc, rng.randf_range(-1, 1) * sc * 0.5)
			var ss := sc * rng.randf_range(0.6, 1.05)
			cl.puffs.append({ o = o, s = Vector2(ss, ss * rng.randf_range(0.5, 0.62)), a = rng.randf_range(0.75, 1.0), i = puffs.size() })
			puffs.append(Color(rng.randf(), 0, 0, 0))
		_hi.append(cl)
		k += 1
	_hmm = MultiMesh.new(); _hmm.transform_format = MultiMesh.TRANSFORM_3D; _hmm.use_colors = true; _hmm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); _hmm.mesh = q
	_hmm.instance_count = puffs.size()
	for i in puffs.size(): _hmm.set_instance_custom_data(i, puffs[i])
	_place_high(Vector3.INF)
	var mi := MultiMeshInstance3D.new(); mi.name = "Atmos495High"; mi.multimesh = _hmm; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 120.0
	Fix499.drawn(mi)
	sw.add_child(mi)
	_high_mi = mi
	stats.high = puffs.size()

func _place_high(cp: Vector3) -> void:
	for cl in _hi:
		var u: float = cl.u
		var c: Vector3 = (cl.p0 as Vector3) + _wind * (HIGH_SPAN * u)
		var f := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))
		if cp != Vector3.INF and _sun_dir != Vector3.ZERO:
			var ang := rad_to_deg((c - cp).normalized().angle_to(_sun_dir))
			f *= smoothstep(SUN_FADE.x, SUN_FADE.y, ang)
		for pf in cl.puffs:
			var s: Vector2 = pf.s
			_hmm.set_instance_transform(int(pf.i), Transform3D(Basis().scaled(Vector3(s.x, s.y, 1.0)), c + (pf.o as Vector3)))
			_hmm.set_instance_color(int(pf.i), Color(1, 1, 1, float(cl.a) * float(pf.a) * f))

# ------------------------------------------------------------------ smoke: far district chimneys
const MAX_PLUMES := 9

## env402's district chimney tops (in SkyWorld's frame), read back from its batch: env361's CBatch keeps every batch's
## transforms in the "xforms" meta, and the chimney is the only 0.7 x 0.7 m box env402 puts on a district roof
static func chimneys(sw: Node3D) -> Array:
	var out: Array = []
	var host := sw.find_child("Env402_sky", false, false) as Node3D
	if host == null: return out
	var to_sw := sw.global_transform.affine_inverse() * host.global_transform
	for c in host.get_children():
		if not (c is MultiMeshInstance3D) or not c.has_meta("xforms"): continue
		var mm := (c as MultiMeshInstance3D).multimesh
		if mm == null or not (mm.mesh is BoxMesh): continue
		for t in (c.get_meta("xforms") as Array):
			var x: Transform3D = t
			if absf(x.basis.x.length() - 0.7) > 0.02 or absf(x.basis.z.length() - 0.7) > 0.02 or x.basis.y.length() < 1.5: continue
			out.append(to_sw * (x.origin + x.basis.y * 0.5))
	return out

static var _pm: StandardMaterial3D
## env402's wisp, with the plume's grey read as written on Forward+ too (true555; it came out pale there). `--no-true555` = env402's own
static func _plume_mat() -> StandardMaterial3D:
	if OS.get_cmdline_user_args().has("--no-true555"): return A4.wisp_mat()
	if _pm == null:
		_pm = A4.wisp_mat().duplicate() as StandardMaterial3D
		_pm.vertex_color_is_srgb = true
	return _pm

static func far_plume(pos: Vector3, i: int, wind: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = "Atmos495Smoke%d" % i
	var q := QuadMesh.new(); q.size = Vector2(9.0, 11.0); p.mesh = q   # soft puffs swelling up the column
	p.material_override = _plume_mat()
	p.local_coords = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos; p.seed = 4950 + i
	p.amount = 22; p.lifetime = 24.0; p.preprocess = 24.0   # a 70-80 m column: it has to clear the near islands' skyline to be seen
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP; p.spread = 6.0
	p.initial_velocity_min = 3.0; p.initial_velocity_max = 3.6
	p.scale_amount_min = 0.7; p.scale_amount_max = 1.3
	p.gravity = wind * 0.32 + Vector3(0, 0.04, 0)
	p.damping_min = 0.08; p.damping_max = 0.16
	p.angle_min = -180.0; p.angle_max = 180.0; p.angular_velocity_min = -8.0; p.angular_velocity_max = 8.0
	var sc := Curve.new(); sc.max_value = 5.0; sc.add_point(Vector2(0, 0.5)); sc.add_point(Vector2(0.35, 1.4)); sc.add_point(Vector2(1, 3.4)); p.scale_amount_curve = sc
	var g := Gradient.new()
	var c := Color(0.58, 0.58, 0.62)      # mid grey: a pale plume vanishes into the haze at 150-300 m (the fog lightens it)
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.5, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.5), Color(c, 0.3), Color(c, 0.0)])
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
		# the chimneys on the side the islands see first (env402 rings its roofs round the rim): a column from the back
		# of a district hides behind its towers
		g.sort_custom(func(a, b): return Vector2(a.x - MID.x, a.z - MID.z).length() < Vector2(b.x - MID.x, b.z - MID.z).length())
		var n := mini(g.size(), 1 + int(rng.randf() < 0.4))
		for j in n:
			if i >= MAX_PLUMES: break
			var t: Vector3 = g[j]
			var e := far_plume(t + Vector3(0, 0.2, 0), i, _wind_w)
			sw.add_child(e)
			_plumes.append(e)
			if log_on: print("[atmos495] smoke at ", sw.to_global(t).snapped(Vector3.ONE * 0.1), " (world)")
			i += 1
	stats.smoke = _plumes.size()

# ------------------------------------------------------------------ birds: far flocks
## [centre, radii, height wobble, angular speed, count]: over the far districts and the cloud sea between them
const FLOCKS := [[Vector3(190, 40, 30), Vector2(55, 38), 6.0, 0.045, 11], [Vector3(-140, 46, -120), Vector2(48, 60), 5.0, -0.04, 9],
	[Vector3(90, 52, -200), Vector2(70, 45), 7.0, 0.035, 13], [Vector3(-175, 30, 80), Vector2(40, 52), 5.0, -0.05, 8],
	[Vector3(40, 22, 190), Vector2(60, 40), 4.0, 0.05, 10]]
const BIRD_SCALE := 2.2
const L764 := preload("res://scripts/level/l764/l764.gd")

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
				# l764: flock588 gave the birds a new shader, and these flocks were not built any more
				if L764.ON and B588.on() and m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("float beat = TIME"): return m
				if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("float sp = 9.0 + INSTANCE_CUSTOM.y * 4.0;"): return m
	return null

func _build_birds(sw: Node3D) -> void:
	var mat: Material = B588.material() if t859() else _bird_mat(sw)
	if mat == null:
		if log_on: print("[atmos495] birds: no SkyWorld bird material, skipped")
		return
	var mesh := B588.mesh() if t859() else _bird_mesh()
	var rng := RandomNumberGenerator.new(); rng.seed = 495003
	for fi in FLOCKS.size():
		var f: Array = FLOCKS[fi]
		var n := Node3D.new(); n.name = "Atmos495Flock"; Fix499.drawn(n); sw.add_child(n)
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
		_flocks.append({ node = n, c = (f[0] as Vector3) + L764.up("a%d" % fi), r = f[1], h = f[2], w = f[3], ph = rng.randf() * TAU })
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
		var vis := shown and cp.distance_to(_sw.to_global(c)) < GATE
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
		_place_high(_sw.to_local(cp))
		_ht = 0.0
	_gate -= dt
	if _gate <= 0.0:
		_gate = 0.5
		for i in _plumes.size():
			var e: CPUParticles3D = _plumes[i]
			var near_ := cp.distance_to(e.global_position) < GATE
			var live := plume_live(i)
			if live: _gone.erase(i)
			var on_ := near_ and live
			if e.emitting != on_:
				e.emitting = on_
			e.visible = near_ and shown and not _gone.has(i)
			if thin != _thin_set: _plume_alpha(e)
		_thin_set = thin
