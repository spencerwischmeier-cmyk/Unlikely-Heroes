extends Node
## env361 air: drifting atmosphere that follows Vesk through each area (PC only; the Terrace and Gardens already have their
## own falling petals and leaves from vfx76, so they are left out). One small CPUParticles3D pair per area class (fine motes
## + a few larger drifters: paper scraps, feathers, ash flecks, arena embers), world-space so they
## drift past as Vesk walks; only the pair of the area Vesk is in (and one beside it near a border) is emitting, the rest
## sleep. The drift leans along the shared wind (wind225's direction). No lights, no shadows, unshaded soft quads,
## about 40 + 10 particles live at a time. `--no-env361-air` leaves it out.
const Device := preload("res://scripts/device.gd")

## area key -> [rect (xz, final coordinates), mote colour, mote size, drifter kind, drifter colours]
const AREAS := {
	"junk": [Rect2(-60, 84, 120, 110), Color(1.0, 0.82, 0.58, 0.55), 0.07, "scrap", [Color(0.85, 0.78, 0.62), Color(0.7, 0.6, 0.5), Color(0.9, 0.86, 0.78)]],
	"plaza": [Rect2(-30, 6, 60, 50), Color(1.0, 0.92, 0.7, 0.5), 0.06, "scrap", [Color(0.96, 0.92, 0.82), Color(0.95, 0.78, 0.5), Color(0.6, 0.8, 0.85)]],
	"docks": [Rect2(48, -20, 130, 70), Color(0.95, 0.97, 1.0, 0.5), 0.07, "feather", [Color(0.95, 0.95, 0.95), Color(0.85, 0.88, 0.92)]],
	"mast": [Rect2(-4, -80, 62, 50), Color(0.9, 0.95, 1.0, 0.45), 0.06, "feather", [Color(0.92, 0.94, 0.96), Color(0.8, 0.84, 0.9)]],
	"arena": [Rect2(-34, -192, 68, 76), Color(1.0, 0.6, 0.25, 0.55), 0.05, "ember", [Color(1.0, 0.6, 0.22), Color(1.0, 0.82, 0.4)]],
	"yard": [Rect2(-70, -190, 120, 100), Color(1.0, 0.7, 0.4, 0.5), 0.06, "ash", [Color(0.32, 0.3, 0.3), Color(0.5, 0.45, 0.42)]],
}
const MARGIN := 14.0
const BOX := Vector3(30, 9, 30)

var L
var _sets := {}       # key -> [motes, drifters]
var _tex_dot: Texture2D
var _tex_leaf: Texture2D

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return not a.has("--no-env361-air") and not Device.phone()

func _ready() -> void:
	process_priority = 210
	for k in AREAS: _sets[k] = _make(k)

func _dot() -> Texture2D:
	if _tex_dot == null:
		var g := GradientTexture2D.new(); g.width = 32; g.height = 32; g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); g.gradient = gr
		_tex_dot = g
	return _tex_dot

func _leaf() -> Texture2D:
	if _tex_leaf == null:   # a rounded leaf / petal / scrap shape with a pale midrib
		var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
		for y in 24:
			for x in 24:
				var p := Vector2((x - 11.5) / 11.5, (y - 11.5) / 11.5)
				var e := p.x * p.x * 1.0 + p.y * p.y * 3.2
				var a := clampf((1.0 - e) * 4.0, 0.0, 1.0)
				var c := 1.0 - 0.18 * (1.0 if absf(p.y) < 0.06 else 0.0)
				img.set_pixel(x, y, Color(c, c, c, a))
		img.generate_mipmaps()
		_tex_leaf = ImageTexture.create_from_image(img)
	return _tex_leaf

func _mat(tex: Texture2D, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex; m.disable_receive_shadows = not preload("res://scripts/level/o618/once618.gd").on(); m.no_depth_test = false
	m.particles_anim_h_frames = 1; m.particles_anim_v_frames = 1
	return m

func _make(key: String) -> Array:
	var d: Array = AREAS[key]
	var wind := preload("res://scripts/level/wind225/wind225.gd").dir()
	var wv := Vector3(wind.x, 0, wind.y)
	# fine motes: soft dots that wander slowly with the wind
	var p := CPUParticles3D.new(); p.name = "Motes_" + key
	var q := QuadMesh.new(); q.size = Vector2(1, 1) * float(d[2]) * 1.3; p.mesh = q
	p.material_override = _mat(_dot())
	p.amount = 44; p.lifetime = 11.0; p.preprocess = 6.0; p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = BOX * 0.5
	p.direction = wv; p.spread = 180.0; p.initial_velocity_min = 0.1; p.initial_velocity_max = 0.45
	p.gravity = wv * 0.22 + Vector3(0, 0.03, 0)
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.5
	var cr := Gradient.new(); cr.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	var mc: Color = d[1]
	cr.colors = PackedColorArray([Color(mc.r, mc.g, mc.b, 0.0), mc, mc, Color(mc.r, mc.g, mc.b, 0.0)]); p.color_ramp = cr
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false; add_child(p)
	# drifters: a few larger leaves / petals / scraps tumbling slowly across
	var s := CPUParticles3D.new(); s.name = "Drift_" + key
	var dq := QuadMesh.new(); dq.size = Vector2(0.2, 0.2); s.mesh = dq
	s.material_override = _mat(_leaf(), d[3] == "ember")
	s.amount = 12; s.lifetime = 14.0; s.preprocess = 8.0; s.local_coords = false
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; s.emission_box_extents = Vector3(BOX.x * 0.5, 4.5, BOX.z * 0.5)
	s.direction = wv; s.spread = 40.0; s.initial_velocity_min = 0.3; s.initial_velocity_max = 0.9
	var kind: String = d[3]
	if kind == "ash": preload("res://scripts/level/true583/true583.gd").std(s.material_override)      # the ash as dark as written, on PC too
	s.gravity = wv * 0.35 + Vector3(0, -0.12 if kind != "ash" else 0.08, 0)
	if kind == "feather": s.gravity = wv * 0.4 + Vector3(0, 0.02, 0)
	if kind == "ember": s.gravity = wv * 0.3 + Vector3(0, 0.45, 0); s.lifetime = 7.0; s.amount = 14
	s.angle_min = -180.0; s.angle_max = 180.0; s.angular_velocity_min = -60.0; s.angular_velocity_max = 60.0
	s.scale_amount_min = 0.55; s.scale_amount_max = 1.2
	var cols: Array = d[4]
	var rr := Gradient.new(); rr.offsets = PackedFloat32Array([0.0, 0.12, 0.85, 1.0])
	var c0: Color = cols[0]
	rr.colors = PackedColorArray([Color(c0.r, c0.g, c0.b, 0.0), Color(c0.r, c0.g, c0.b, 0.9), Color(c0.r, c0.g, c0.b, 0.9), Color(c0.r, c0.g, c0.b, 0.0)])
	s.color_ramp = rr
	if cols.size() > 1:   # a second colour: random per-particle hue from an initial ramp
		var ir := Gradient.new(); ir.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / maxf(cols.size() - 1, 1)))
		ir.colors = PackedColorArray(cols.map(func(c): return Color(c.r / maxf(c0.r, 0.05), c.g / maxf(c0.g, 0.05), c.b / maxf(c0.b, 0.05), 1.0).clamp()))
		s.color_initial_ramp = ir
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.emitting = false; add_child(s)
	return [p, s]

func _physics_process(_dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pos: Vector3 = pl.global_position
	var xz := Vector2(pos.x, pos.z)
	for k in _sets:
		var near: bool = (AREAS[k][0] as Rect2).grow(MARGIN).has_point(xz)
		for e in _sets[k]:
			var c := e as CPUParticles3D
			if near:
				c.global_position = pos + Vector3(0, 3.0, 0)
				if not c.emitting:
					preload("res://scripts/level/fx482/fx482.gd").warm_restart(c)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
			elif c.emitting:
				c.emitting = false
