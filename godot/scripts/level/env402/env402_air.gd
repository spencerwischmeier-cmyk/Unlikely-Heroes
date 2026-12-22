extends Node
## env402 air (PC only, `--no-env402-air` = off for the follow-me dust; the press and yard emitters belong to their
## areas). Atmosphere that reads at play distance with existing kinds of effect (CPU particles, soft unshaded quads):
##  - junk: a low warm dust drift along the junkyard, Halt and Works floors, following Vesk (8 big faint sprites at
##    ankle to knee height, moving with the shared wind). Kept faint so the first walk to the plaza stays readable.
##  - press: dust kicked up round the crusher's foot and slow sparks drifting off the ram (built by e402_junk.gd).
##  - yard: soft steam plumes rising past the Crane Yard's deck edges (built by e402_yard.gd).
## Static emitters (named E402_near_*) only run while Vesk is within their wake distance; the press's warning lamps
## pulse only then too. No lights, no shadows, cached materials, nothing allocated per frame.
const K2 := preload("res://scripts/level/env402/env402_kit.gd")

const JUNK := Rect2(-52, 84, 100, 106)    # junkyard pocket, Scrapline Halt, the Works, heap, hull, lookout (x, z)
const WAKE := 70.0

static var _soft_tex: GradientTexture2D
static var _mats := {}

var _dust: CPUParticles3D
var _near: Array = []      # [emitter, wake distance]
var _t := 0.0
var _near_press := false
var _scan := 0
var _log := OS.get_cmdline_user_args().has("--env402-log")

static func soft() -> GradientTexture2D:
	if _soft_tex == null:
		var g := GradientTexture2D.new(); g.width = 64; g.height = 64; g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); g.gradient = gr
		_soft_tex = g
	return _soft_tex

static func mat(additive: bool) -> StandardMaterial3D:
	var k := "add" if additive else "mix"
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft(); m.disable_receive_shadows = not preload("res://scripts/level/o618/once618.gd").on()
	_mats[k] = m
	return m

static func _wind() -> Vector3:
	var w: Vector2 = preload("res://scripts/level/wind225/wind225.gd").dir()
	return Vector3(w.x, 0, w.y)

static func _ramp(c: Color, a: float, ins := 0.2, outs := 0.75) -> Gradient:
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, ins, outs, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, a), Color(c, a * 0.8), Color(c, 0.0)])
	return g

static func _base(name_: String, size: float, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = name_
	var q := QuadMesh.new(); q.size = Vector2(size, size); p.mesh = q
	p.material_override = mat(additive)
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p

## dust round the press foot: soft warm-grey puffs that swell and lean off downwind
static func press_dust(pos: Vector3) -> CPUParticles3D:
	var p := _base("E402_near_press_dust", 1.5, false)
	p.position = pos
	p.amount = 9; p.lifetime = 4.5; p.preprocess = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(1.4, 0.25, 1.3)
	p.direction = Vector3(0, 1, 0); p.spread = 35.0; p.initial_velocity_min = 0.15; p.initial_velocity_max = 0.45
	p.gravity = _wind() * 0.3 + Vector3(0, 0.05, 0)
	var sc := Curve.new(); sc.max_value = 3.0; sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(1, 2.4)); p.scale_amount_curve = sc
	p.color_ramp = _ramp(Color(0.93, 0.88, 0.8), 0.7, 0.15, 0.6)
	p.visibility_range_end = 80.0
	return p

## slow sparks drifting off the ram: tiny hot glints that float up and away with the wind, cooling to nothing
static func press_sparks(pos: Vector3) -> CPUParticles3D:
	var p := _base("E402_near_press_sparks", 0.08, true)
	p.position = pos
	p.amount = 14; p.lifetime = 3.2; p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(0.9, 0.1, 1.1)
	p.direction = Vector3(0, 1, 0); p.spread = 50.0; p.initial_velocity_min = 0.5; p.initial_velocity_max = 1.4
	p.gravity = _wind() * 0.5 + Vector3(0, 0.15, 0)
	p.damping_min = 0.2; p.damping_max = 0.5
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.1, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 0.9, 0.6, 0.0), Color(1, 0.85, 0.5, 1.0), Color(1, 0.5, 0.15, 0.8), Color(0.9, 0.25, 0.05, 0.0)])
	p.color_ramp = g
	p.visibility_range_end = 80.0
	return p

## a steam plume rising from under a deck lip past the railing: a thin column of small wisps, dense at the lip and
## fading as it climbs, leaning out over the drop with the wind (the inward part of the wind is dropped, so it never
## drifts back over the deck). `n` = the rim's outward normal.
static var _wisp_tex: ImageTexture
static var _wisp_mat: StandardMaterial3D

static func wisp_mat() -> StandardMaterial3D:
	if _wisp_mat == null:
		var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 32:
				var u := (x - 15.5) / 15.5; var v := (y - 31.5) / 31.5
				var e := u * u + v * v
				var brk := 0.82 + 0.18 * sin(v * 2.6 + u * 1.7)   # one soft lobe of variation (no fine pattern: it showed as a checker up close)
				img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - e, 0.0, 1.0), 1.5) * brk))
		img.generate_mipmaps()
		_wisp_tex = ImageTexture.create_from_image(img)
		_wisp_mat = mat(false).duplicate() as StandardMaterial3D
		_wisp_mat.albedo_texture = _wisp_tex
	return _wisp_mat

static func plume(pos: Vector3, i: int, n := Vector3.ZERO) -> CPUParticles3D:
	var p := _base("E402_near_plume_%d" % i, 1.0, false)
	(p.mesh as QuadMesh).size = Vector2(0.6, 0.95)
	p.material_override = wisp_mat()
	p.position = pos
	p.amount = 18; p.lifetime = 3.8; p.preprocess = 4.0
	p.seed = 4020 + i
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.22
	p.direction = (Vector3.UP + n * 0.25).normalized(); p.spread = 7.0
	p.initial_velocity_min = 1.1; p.initial_velocity_max = 1.7
	var w := _wind()
	w -= n * minf(0.0, w.dot(n))
	p.gravity = w * 0.6 + n * 0.12 + Vector3(0, 0.05, 0)
	p.damping_min = 0.25; p.damping_max = 0.45
	p.angle_min = -180.0; p.angle_max = 180.0; p.angular_velocity_min = -25.0; p.angular_velocity_max = 25.0
	var sc := Curve.new(); sc.max_value = 3.0; sc.add_point(Vector2(0, 0.45)); sc.add_point(Vector2(0.4, 1.0)); sc.add_point(Vector2(1, 1.7)); p.scale_amount_curve = sc
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.06, 0.35, 1.0])
	var c := Color(0.97, 0.97, 0.98)
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.75), Color(c, 0.32), Color(c, 0.0)])
	p.color_ramp = g
	p.visibility_range_end = 110.0
	return p

func _ready() -> void:
	process_priority = 212
	_dust = _base("Dust_junk", 3.4, false)
	_dust.amount = 8; _dust.lifetime = 9.0; _dust.preprocess = 6.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _dust.emission_box_extents = Vector3(15, 0.25, 15)
	var wv := _wind()
	_dust.direction = wv; _dust.spread = 20.0; _dust.initial_velocity_min = 0.7; _dust.initial_velocity_max = 1.3
	_dust.gravity = wv * 0.08
	_dust.scale_amount_min = 0.7; _dust.scale_amount_max = 1.3
	_dust.color_ramp = _ramp(Color(0.95, 0.88, 0.76), 0.4, 0.25, 0.7)
	add_child(_dust)
	_collect.call_deferred()

func _collect() -> void:
	_near.clear()
	var me := get_parent()
	if me == null or me.get_parent() == null: return
	for h in me.get_parent().get_children():
		if not String(h.name).begins_with("Env402_"): continue
		for n in h.get_children():
			if n is CPUParticles3D and String(n.name).begins_with("E402_near_"):
				_near.append([n, 60.0 if String(n.name).contains("press") else WAKE])

func _physics_process(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pos: Vector3 = pl.global_position
	# the follow-me junk dust
	if JUNK.has_point(Vector2(pos.x, pos.z)):
		_dust.global_position = pos + Vector3(0, 0.45, 0)
		if not _dust.emitting:
			preload("res://scripts/level/fx482/fx482.gd").warm_restart(_dust)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
			if _log: print("[env402] air on: junk dust at ", _dust.global_position)
	elif _dust.emitting:
		_dust.emitting = false
	# the static emitters: wake the near ones (checked a few per frame)
	if _near.is_empty(): return
	_scan = (_scan + 1) % _near.size()
	var e: Array = _near[_scan]
	var c := e[0] as CPUParticles3D
	if not is_instance_valid(c): return
	var near: bool = c.global_position.distance_to(pos) < float(e[1])
	if near and not c.emitting:
		preload("res://scripts/level/fx482/fx482.gd").warm_restart(c)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
		if _log: print("[env402] air on: ", c.name, " at ", c.global_position, " vis ", c.is_visible_in_tree(), " amt ", c.amount)
	elif not near and c.emitting:
		c.emitting = false
	if String(c.name) == "E402_near_press_dust": _near_press = near
	# the press lamps pulse while Vesk is near (a slow double blink)
	if _near_press:
		_t += dt
		var ph := fmod(_t, 1.6)
		var on := (ph < 0.18) or (ph > 0.36 and ph < 0.54)
		preload("res://scripts/level/a11y440/a11y440.gd").lamp(K2.beacon_mat(), 4.0 if on else 0.6)   # a11y440: reduced flashing eases it
