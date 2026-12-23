extends Node
## env422 air (PC only; `--no-env422-air` = off for the follow-me sets; the static emitters belong to their areas).
## Small-scale atmosphere with existing kinds of effect (CPU particles, soft unshaded alpha quads; nothing additive,
## so nothing can feed the glow), every drift leaning along the shared wind (wind225):
##  - gardens (follow-me while Vesk is in the Roof Gardens, the Promenade, the Conservatory, the Sky Tree or the Hive
##    Grove): sunlit pollen motes drifting up and along, and a few butterflies flitting in loose loops, wings beating.
##  - hives: bees busy round the two climbable hives' mouths (static, built by e422_gardens.gd).
##  - market: steam from the stalls' pots and kettles, a thread of incense at the spice stall (e422_market.gd).
##  - docks: cloud mist welling up past the piers' rims, a burst standpipe spraying out over the edge, windsocks that
##    swing round to the wind and fill and sag with its gusts (e422_docks.gd).
## Static emitters (named E422_near_*) only run while Vesk is within WAKE of them; windsocks move only then too.
## No lights, no shadows, cached materials, nothing allocated per frame.
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")

## the gardens complex, final coordinates (x, z): Roof Gardens, Promenade, Conservatory, Sky Tree, Hive Grove
const GARDENS := [Rect2(-72, -16, 24, 22), Rect2(-58, -42, 10, 30), Rect2(-100, -76, 46, 42)]
const WAKE := 60.0

static var _bfly_mat: StandardMaterial3D
static var _mats := {}

var _sets: Array = []       # follow-me gardens emitters
var _near: Array = []       # [emitter, wake]
var _socks: Array = []      # windsock pivots
var _scan := 0
var _t := 0.0
var _log := OS.get_cmdline_user_args().has("--env422-log")

static func _wind() -> Vector3:
	var w: Vector2 = W225.dir()
	return Vector3(w.x, 0, w.y)

static func _soft_mat() -> StandardMaterial3D:
	return A4.mat(false)      # env402's cached soft alpha billboard (unshaded, not additive)

static func _alpha_ramp(c: Color, peaks: Array, offs: Array) -> Gradient:
	var g := Gradient.new(); g.offsets = PackedFloat32Array(offs)
	var cs := PackedColorArray()
	for a in peaks: cs.append(Color(c, float(a)))
	g.colors = cs
	return g

static func _base(name_: String, w: float, h: float, m: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = name_
	var q := QuadMesh.new(); q.size = Vector2(w, h); p.mesh = q
	p.material_override = m
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p

# ------------------------------------------------------------------ gardens
static func pollen() -> CPUParticles3D:
	var wv := _wind()
	var p := _base("Pollen_gardens", 0.12, 0.12, _soft_mat())
	p.amount = 50; p.lifetime = 9.0; p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(8, 2.0, 8)
	p.direction = Vector3(wv.x, 0.5, wv.z); p.spread = 180.0; p.initial_velocity_min = 0.05; p.initial_velocity_max = 0.25
	p.gravity = wv * 0.18 + Vector3(0, 0.035, 0)
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.5
	p.color_ramp = _alpha_ramp(Color(1.0, 0.9, 0.5), [0.0, 1.0, 1.0, 0.0], [0.0, 0.2, 0.8, 1.0])
	return p

static func bfly_mat() -> StandardMaterial3D:
	if _bfly_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var u := (x - 15.5) / 15.5; var v := (y - 15.5) / 15.5
				var au := absf(u)
				var a := 0.0
				# upper wings (bigger) and lower wings, both sides; a thin dark body down the middle
				var e1 := pow((au - 0.48) / 0.46, 2) + pow((v + 0.22) / 0.5, 2)
				var e2 := pow((au - 0.36) / 0.32, 2) + pow((v - 0.45) / 0.36, 2)
				if e1 < 1.0 or e2 < 1.0: a = 1.0
				var c := Color(1, 1, 1, a)
				if e1 < 1.0 and e1 > 0.62: c = Color(0.55, 0.55, 0.55, a)   # darker wing edge
				if au < 0.07 and absf(v) < 0.7: c = Color(0.12, 0.1, 0.08, 1.0)
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
		m.albedo_texture = ImageTexture.create_from_image(img); m.disable_receive_shadows = not preload("res://scripts/level/o618/once618.gd").on()
		_bfly_mat = m
	return _bfly_mat

static func butterflies() -> CPUParticles3D:
	var wv := _wind()
	var p := _base("Butterflies_gardens", 0.3, 0.3, bfly_mat())
	p.amount = 8; p.lifetime = 7.0; p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(4.5, 0.8, 4.5)
	p.direction = Vector3(1, 0.3, 0); p.spread = 180.0; p.initial_velocity_min = 0.5; p.initial_velocity_max = 0.9
	p.gravity = wv * 0.12 + Vector3(0, 0.02, 0)
	p.tangential_accel_min = -1.0; p.tangential_accel_max = 1.0
	p.damping_min = 0.7; p.damping_max = 0.9      # keeps the loops tight: without it the swirl speeds them off out of view
	p.angle_min = -25.0; p.angle_max = 25.0
	p.scale_amount_min = 0.8; p.scale_amount_max = 1.2
	# wing beat: the x scale snaps between open and edge-on about three times a second
	p.split_scale = true
	var cx := Curve.new(); cx.bake_resolution = 512
	var beats := 42
	for k in beats + 1:
		cx.add_point(Vector2(float(k) / beats, 1.0 if k % 2 == 0 else 0.22))
	var cy := Curve.new(); cy.add_point(Vector2(0, 1.0)); cy.add_point(Vector2(1, 1.0))
	p.scale_curve_x = cx; p.scale_curve_y = cy; p.scale_curve_z = cy
	# a few garden colours, picked per butterfly
	var ci := Gradient.new(); ci.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 0.8, 1.0])
	ci.colors = PackedColorArray([Color(1.0, 0.95, 0.88), Color(1.0, 0.78, 0.25), Color(0.98, 0.62, 0.3), Color(0.55, 0.78, 1.0), Color(1.0, 0.95, 0.88)])
	p.color_initial_ramp = ci
	p.color_ramp = _alpha_ramp(Color(1, 1, 1), [0.0, 1.0, 1.0, 0.0], [0.0, 0.08, 0.92, 1.0])
	preload("res://scripts/level/g743/g743.gd").butterflies(p)      # g743: real wings on PC
	return p

## a bee: a hard little dark body with an amber band (alpha scissor, so it reads as a speck, not a smudge)
static var _bee_mat: StandardMaterial3D
static func bee_mat() -> StandardMaterial3D:
	if _bee_mat == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var u := (x - 7.5) / 7.5; var v := (y - 7.5) / 7.5
				var a := 1.0 if u * u / 0.55 + v * v < 1.0 else 0.0
				var c := Color(0.95, 0.68, 0.12, a) if absf(u) < 0.22 else Color(0.12, 0.09, 0.03, a)
				img.set_pixel(x, y, c)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
		m.albedo_texture = ImageTexture.create_from_image(img); m.disable_receive_shadows = not preload("res://scripts/level/o618/once618.gd").on()
		_bee_mat = m
	return _bee_mat

## bees round a hive's mouth: small dark-gold specks looping close in (pulled back to the centre, swirling round it)
static func bees(pos: Vector3, i: int) -> CPUParticles3D:
	var p := _base("E422_near_bees_%d" % i, 0.075, 0.075, bee_mat())
	p.position = pos; p.seed = 4220 + i
	p.amount = 16; p.lifetime = 3.0; p.preprocess = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.9
	p.direction = Vector3(1, 0.2, 0); p.spread = 180.0; p.initial_velocity_min = 0.8; p.initial_velocity_max = 1.5
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -2.2; p.radial_accel_max = -1.4
	p.tangential_accel_min = -3.0; p.tangential_accel_max = 3.0
	p.damping_min = 2.0; p.damping_max = 3.0
	p.color = Color(1, 1, 1)
	p.visibility_range_end = 45.0
	return p

# ------------------------------------------------------------------ market
## steam off a pot or kettle (`smoke` = a thin bluish incense thread instead): small wisps, dense low, gone in ~1.5 m
static func stall_steam(pos: Vector3, i: int, smoke := false) -> CPUParticles3D:
	var wv := _wind()
	var p := _base("E422_near_steam_%d" % i, 0.32 if not smoke else 0.18, 0.5 if not smoke else 0.42, A4.wisp_mat())
	p.position = pos; p.seed = 4240 + i
	p.amount = 10 if not smoke else 9; p.lifetime = 2.6 if not smoke else 3.4; p.preprocess = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.1 if not smoke else 0.03
	p.direction = Vector3.UP; p.spread = 8.0
	p.initial_velocity_min = 0.45 if not smoke else 0.3; p.initial_velocity_max = 0.75 if not smoke else 0.45
	p.gravity = wv * (0.35 if not smoke else 0.22) + Vector3(0, 0.04, 0)
	p.damping_min = 0.1; p.damping_max = 0.25
	p.angle_min = -180.0; p.angle_max = 180.0; p.angular_velocity_min = -30.0; p.angular_velocity_max = 30.0
	var sc := Curve.new(); sc.max_value = 3.0; sc.add_point(Vector2(0, 0.4)); sc.add_point(Vector2(0.5, 1.0)); sc.add_point(Vector2(1, 1.8)); p.scale_amount_curve = sc
	var c := Color(0.98, 0.98, 0.98) if not smoke else Color(0.8, 0.8, 0.88)
	p.color_ramp = _alpha_ramp(c, [0.0, 0.6 if not smoke else 0.5, 0.25, 0.0], [0.0, 0.08, 0.4, 1.0])
	p.visibility_range_end = 55.0
	return p

# ------------------------------------------------------------------ docks
## cloud mist welling up past a pier's rim from the cloud sea below: big faint wisps along `ext` metres of rim, rising
## slowly and leaning out with the wind (the inward part of the wind is dropped, so it never drifts over the deck)
static func rim_mist(pos: Vector3, i: int, n: Vector3, ext: float) -> CPUParticles3D:
	var p := _base("E422_near_mist_%d" % i, 2.4, 2.8, A4.wisp_mat())
	p.position = pos; p.seed = 4260 + i
	p.amount = 8; p.lifetime = 7.0; p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var along := Vector3.UP.cross(n).normalized()
	p.emission_box_extents = Vector3(absf(along.x) * ext + 0.4, 0.3, absf(along.z) * ext + 0.4)
	p.direction = (Vector3.UP + n * 0.3).normalized(); p.spread = 10.0
	p.initial_velocity_min = 0.35; p.initial_velocity_max = 0.6
	var w := _wind(); w -= n * minf(0.0, w.dot(n))
	p.gravity = w * 0.25 + n * 0.06
	p.damping_min = 0.05; p.damping_max = 0.12
	p.angle_min = -180.0; p.angle_max = 180.0; p.angular_velocity_min = -8.0; p.angular_velocity_max = 8.0
	var sc := Curve.new(); sc.max_value = 3.0; sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(1, 1.6)); p.scale_amount_curve = sc
	p.color_ramp = _alpha_ramp(Color(0.97, 0.98, 1.0), [0.0, 0.42, 0.2, 0.0], [0.0, 0.25, 0.6, 1.0])
	p.visibility_range_end = 110.0
	return p

## a burst standpipe spraying out over the pier edge: a fan of droplets arcing out and falling away with the wind, and
## a faint mist hanging round the arc. Returns [droplets, mist].
static func spray(pos: Vector3, i: int, n: Vector3) -> Array:
	var wv := _wind()
	var d := _base("E422_near_spray_%d" % i, 0.09, 0.09, _soft_mat())
	d.position = pos; d.seed = 4280 + i
	d.amount = 60; d.lifetime = 1.1; d.preprocess = 1.0
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; d.emission_sphere_radius = 0.05
	d.direction = (n + Vector3.UP * 0.75).normalized(); d.spread = 11.0
	d.initial_velocity_min = 3.4; d.initial_velocity_max = 4.4
	d.gravity = Vector3(0, -9.0, 0) + wv * 1.2
	d.scale_amount_min = 0.6; d.scale_amount_max = 1.3
	d.color_ramp = _alpha_ramp(Color(0.7, 0.82, 0.94), [0.0, 1.0, 0.8, 0.0], [0.0, 0.05, 0.75, 1.0])
	d.visibility_range_end = 60.0
	var m := _base("E422_near_spraymist_%d" % i, 0.9, 0.9, _soft_mat())
	m.position = pos + n * 1.1 + Vector3(0, 0.45, 0); m.seed = 4290 + i
	m.amount = 7; m.lifetime = 1.8; m.preprocess = 1.5
	m.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = 0.45
	m.direction = n; m.spread = 30.0; m.initial_velocity_min = 0.3; m.initial_velocity_max = 0.7
	m.gravity = wv * 0.6 + Vector3(0, -0.2, 0)
	var sc := Curve.new(); sc.max_value = 3.0; sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(1, 1.7)); m.scale_amount_curve = sc
	m.color_ramp = _alpha_ramp(Color(0.86, 0.92, 0.98), [0.0, 0.4, 0.2, 0.0], [0.0, 0.2, 0.6, 1.0])
	m.visibility_range_end = 60.0
	return [d, m]

# ------------------------------------------------------------------ node
func _ready() -> void:
	process_priority = 213
	_sets = [pollen(), butterflies()]
	for s in _sets: add_child(s)
	_collect.call_deferred()

func _collect() -> void:
	_near.clear(); _socks.clear()
	var me := get_parent()
	if me == null or me.get_parent() == null: return
	for h in me.get_parent().get_children():
		if not String(h.name).begins_with("Env422_"): continue
		for n in h.get_children():
			if n is CPUParticles3D and String(n.name).begins_with("E422_near_"):
				_near.append([n, WAKE])
			elif n is Node3D and String(n.name).begins_with("E422_sock"):
				_socks.append(n)

static func in_gardens(xz: Vector2) -> bool:
	for r in GARDENS:
		if (r as Rect2).has_point(xz): return true
	return false

func _physics_process(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pos: Vector3 = pl.global_position
	# the follow-me gardens set (only on the garden decks, y > 6: the Terrace's tier 4 lies under the gardens)
	var g := pos.y > 6.0 and in_gardens(Vector2(pos.x, pos.z))
	for k in _sets.size():
		var c: CPUParticles3D = _sets[k]
		if g:
			c.global_position = pos + Vector3(0, 1.6 if k == 0 else 1.1, 0)
			if not c.emitting:
				preload("res://scripts/level/fx482/fx482.gd").warm_restart(c)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
				if _log: print("[env422] air on: ", c.name, " at ", c.global_position)
		elif c.emitting:
			c.emitting = false
	# the static emitters: wake the near ones (one checked per frame)
	if not _near.is_empty():
		_scan = (_scan + 1) % _near.size()
		var e: Array = _near[_scan]
		var s := e[0] as CPUParticles3D
		if is_instance_valid(s):
			var near: bool = s.global_position.distance_to(pos) < float(e[1])
			if near and not s.emitting:
				preload("res://scripts/level/fx482/fx482.gd").warm_restart(s)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
				if _log: print("[env422] air on: ", s.name, " at ", s.global_position)
			elif not near and s.emitting:
				s.emitting = false
	# the windsocks: swing round downwind, fill with the gusts and sag in the lulls (only near Vesk)
	_t += dt
	var wv := _wind()
	var yaw := atan2(-wv.z, wv.x)
	var peak: float = W225.STRENGTH * (0.7 + W225.GUSTY)
	for i in _socks.size():
		var sk := _socks[i] as Node3D
		if not is_instance_valid(sk): continue
		var sp := sk.global_position
		if sp.distance_squared_to(pos) > 80.0 * 80.0: continue
		var k := clampf(W225.strength_at(sp, _t) / peak, 0.0, 1.0)
		var wob := sin(_t * 2.3 + i * 1.7) * 0.12 + sin(_t * 5.1 + i) * 0.05
		sk.rotation = Vector3(sin(_t * 3.7 + i) * 0.06 * k, yaw + wob * (0.4 + k), -lerpf(0.75, 0.12, k))
