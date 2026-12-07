extends RefCounted
## card94: one small shared texture set for soft particle cards (droplet, soft dot, ring) so effects that used
## to render as flat hard-edged squares/rectangles (fountain spill, dust motes, embers, sparks, sparkles) read
## as soft shapes. Procedural 32 px images, built once, shared by every effect; no lights, no instance uniforms.
## `--no-card94` makes every getter return null (old untextured look) and skips the basin splash rings.
## Spec: beta pass 16 (fountain cards).
static var _t: Dictionary = {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-card94")

static func _img(w: int, h: int, f: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_LA8)
	for y in h:
		for x in w:
			var a: float = clampf(f.call((x + 0.5) / w * 2.0 - 1.0, (y + 0.5) / h * 2.0 - 1.0), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

## round soft dot: alpha falls off smoothly to 0 at the edge
static func soft() -> Texture2D:
	if not on(): return null
	if not _t.has("soft"):
		_t["soft"] = _img(32, 32, func(u: float, v: float) -> float: var d := sqrt(u * u + v * v); var k := clampf(1.0 - d, 0.0, 1.0); return k * k * (3.0 - 2.0 * k))
	return _t["soft"]

## teardrop: round soft head at the bottom, tapering streak above (v up is negative); white core, soft rim
static func drop() -> Texture2D:
	if not on(): return null
	if not _t.has("drop"):
		_t["drop"] = _img(16, 32, func(u: float, v: float) -> float:
			var t := (v + 1.0) * 0.5  # 0 top .. 1 bottom
			var half := lerpf(0.12, 0.8, smoothstep(0.0, 0.8, t)) * (1.0 if t < 0.8 else sqrt(maxf(0.0, 1.0 - (t - 0.8) / 0.2)))
			var d := absf(u) / maxf(half, 0.001)
			var k := clampf(1.0 - d, 0.0, 1.0)
			return k * (0.35 + 0.65 * t) * (k * (3.0 - 2.0 * k)))
	return _t["drop"]

## thin soft ring (for flat splash ripples)
static func ring() -> Texture2D:
	if not on(): return null
	if not _t.has("ring"):
		_t["ring"] = _img(48, 48, func(u: float, v: float) -> float: var d := sqrt(u * u + v * v); var k := clampf(1.0 - absf(d - 0.72) / 0.22, 0.0, 1.0); return k * k * (3.0 - 2.0 * k) * clampf((1.0 - d) * 6.0, 0.0, 1.0))
	return _t["ring"]

## give an existing unshaded billboard particle material the soft dot (no-op with --no-card94)
static func soften(m: StandardMaterial3D) -> StandardMaterial3D:
	var t := soft()
	if t != null: m.albedo_texture = t; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static var _wm: Dictionary = {}
## shared fountain materials: "drop" blue-white alpha billboard, "ring" flat additive ripple
static func water_mat(kind: String) -> StandardMaterial3D:
	if _wm.has(kind): return _wm[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "ring":
		m.albedo_texture = ring(); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(0.75, 0.95, 1.0)
	else:
		m.albedo_texture = drop(); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
		m.albedo_color = Color(0.82, 0.95, 1.0)
	_wm[kind] = m
	return m

static var _wq: Dictionary = {}
static func water_quad(kind: String) -> QuadMesh:
	if _wq.has(kind): return _wq[kind]
	var q := QuadMesh.new()
	if kind == "ring": q.size = Vector2(1.0, 1.0); q.orientation = PlaneMesh.FACE_Y
	else: q.size = Vector2(0.17, 0.34)
	_wq[kind] = q
	return q

## ripple rings where the spill lands on the basin (a few flat additive quads that grow and fade)
static func splash_rings(parent: Node3D, pos: Vector3, radius: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = "Card94Splash"
	p.mesh = water_quad("ring"); p.material_override = water_mat("ring")
	p.amount = amount; p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP; p.emission_ring_radius = radius; p.emission_ring_inner_radius = radius * 0.9; p.emission_ring_height = 0.0
	p.direction = Vector3.UP; p.spread = 0.0; p.initial_velocity_min = 0.0; p.initial_velocity_max = 0.0; p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5; p.scale_amount_max = 0.9
	var c := Curve.new(); c.add_point(Vector2(0, 0.25)); c.add_point(Vector2(1, 1.3)); p.scale_amount_curve = c
	var ramp := Gradient.new(); ramp.set_color(0, Color(1, 1, 1, 0.7)); ramp.set_color(1, Color(1, 1, 1, 0.0)); p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	parent.add_child(p)
	return p
