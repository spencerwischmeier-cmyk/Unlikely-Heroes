extends RefCounted
## lamp531 (`--no-lamp531` leaves it out; PC only): the level's blinking signal lights were plain glowing balls stuck on a
## tub, or on nothing. Each is now a ribbed glass lens on a flanged foot under a wire guard, and the freight depot's hanging
## lamps are hollow enamel shades with a bulb in a cage. Same places, sizes, colours, materials and blinking.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-lamp531") and preload("res://scripts/device.gd").tier() == "pc"
const K511 := preload("res://scripts/level/kit511/kit511.gd")
## The lens for a ball of radius 1: radius, height, how brightly it glows there (dark in the grooves between the ribs).
const LENS := [[0.0, 1.0, 1.0], [0.3, 0.965, 1.0], [0.55, 0.86, 1.0], [0.72, 0.7, 0.9], [0.79, 0.58, 0.9], [0.73, 0.5, 0.1], [0.84, 0.42, 1.0],
	[0.86, 0.22, 1.0], [0.76, 0.14, 0.1], [0.87, 0.06, 1.0], [0.87, -0.16, 1.0], [0.77, -0.24, 0.1], [0.86, -0.32, 1.0], [0.84, -0.6, 0.6], [0.0, -0.6, 0.2]]
static var _meshes := {}
static var _glow: ImageTexture
static var _steel: StandardMaterial3D

## Turns the glowing ball `ball` (radius `r`) into a signal light. `foot` is the tub under it, if it had one.
static func signal_light(ball: MeshInstance3D, r: float, foot: MeshInstance3D = null) -> void:
	if not ON: return
	ball.set_meta("bulb531", r)   # walk162 still finds the off-world sign's bulb after its sphere became a lens
	ball.mesh = lens(r)
	_ribs(ball.material_override as StandardMaterial3D)
	if foot == null:
		foot = MeshInstance3D.new(); foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foot.visibility_range_end = ball.visibility_range_end
		ball.add_child(foot); foot.mesh = guard(r, Vector3.ZERO)
	else: foot.mesh = guard(r, ball.position - foot.position)
	foot.material_override = steel()

## The same for a MultiMesh of glowing balls: the guards ride along as a second MultiMesh.
static func signal_lights(balls: MultiMeshInstance3D, r: float) -> void:
	if not ON: return
	_ribs(balls.material_override as StandardMaterial3D)
	var g := MultiMeshInstance3D.new(); g.multimesh = preload("res://scripts/level/f755/f755.gd").copy(balls.multimesh); g.multimesh.mesh = guard(r, Vector3.ZERO)
	g.material_override = steel(); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visibility_range_end = balls.visibility_range_end
	balls.multimesh.mesh = lens(r)
	balls.add_child(g)

## The depot's hanging lamp: `shade` (0.35 high, 0.55 wide at the bottom) and the `bulb` 0.15 below its middle.
static func hanging(shade: MeshInstance3D, bulb: MeshInstance3D) -> void:
	if not ON: return
	if not _meshes.has("shade"):
		var m := ArrayMesh.new()
		var out := _tool()
		_put(out, K511._lathe([Vector2(0, 0.3), Vector2(0.09, 0.3), Vector2(0.1, 0.28), Vector2(0.1, 0.19), Vector2(0.15, 0.17), Vector2(0.2, 0.13), Vector2(0.27, 0.04),
			Vector2(0.38, -0.07), Vector2(0.52, -0.145), Vector2(0.55, -0.15), Vector2(0.558, -0.163), Vector2(0.55, -0.175), Vector2(0.54, -0.175)]))
		for i in 6:            # the cage round the bulb
			var a := TAU * i / 6.0; var d := Vector3(cos(a), 0, sin(a))
			_wire(out, [d * 0.23 + Vector3(0, -0.02, 0), d * 0.24 + Vector3(0, -0.2, 0), d * 0.17 + Vector3(0, -0.31, 0), Vector3(0, -0.355, 0)], 0.008)
		_put(out, K511.rim(0.24, 0.008), Vector3(0, -0.2, 0))
		out.commit(m); m.surface_set_material(0, steel())
		var inside := _tool()
		_put(inside, K511._lathe([Vector2(0.54, -0.175), Vector2(0.52, -0.16), Vector2(0.37, -0.085), Vector2(0.255, 0.03), Vector2(0.18, 0.12), Vector2(0.1, 0.15), Vector2(0, 0.15)]))
		var white := StandardMaterial3D.new(); white.albedo_color = Color(0.86, 0.84, 0.78); white.roughness = 0.35
		inside.commit(m); m.surface_set_material(1, white)
		_meshes["shade"] = m
		_meshes["bulb"] = K511._lathe([Vector2(0, 0.24), Vector2(0.07, 0.24), Vector2(0.075, 0.13), Vector2(0.12, 0.08), Vector2(0.165, 0.02), Vector2(0.18, -0.05),
			Vector2(0.165, -0.11), Vector2(0.12, -0.155), Vector2(0.06, -0.177), Vector2(0, -0.18)])
	shade.mesh = _meshes["shade"]; shade.material_override = null
	bulb.mesh = _meshes["bulb"]

static func lens(r: float) -> Mesh:
	var key := "lens %.3f" % r
	if not _meshes.has(key):
		var line: Array[Vector2] = []
		for p in LENS: line.append(Vector2(p[0], p[1]) * r)
		_meshes[key] = K511._lathe(line)
	return _meshes[key]

## Foot, collar and wire guard for a lens of radius `r` centred at `at`.
static func guard(r: float, at: Vector3) -> Mesh:
	var key := "guard %.3f %s" % [r, at.snapped(Vector3.ONE * 0.001)]
	if not _meshes.has(key):
		var st := _tool()
		_put(st, K511._lathe([Vector2(0, -0.45) * r, Vector2(0.9, -0.45) * r, Vector2(0.97, -0.5) * r, Vector2(0.97, -0.78) * r, Vector2(0.9, -0.84) * r, Vector2(0.92, -1.06) * r,
			Vector2(1.17, -1.12) * r, Vector2(1.2, -1.17) * r, Vector2(1.2, -1.3) * r, Vector2(0, -1.3) * r]), at)
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0; var d := Vector3(cos(a), 0, sin(a)) * r
			var pts: Array[Vector3] = []
			for p in [[0.95, -0.6], [1.0, -0.2], [1.0, 0.35], [0.88, 0.76], [0.55, 1.04], [0.0, 1.13]]: pts.append(at + d * p[0] + Vector3(0, r * p[1], 0))
			_wire(st, pts, r * 0.04)
			_put(st, K511.tube(r * 0.07, r * 0.07, r * 0.08), at + d * 1.06 + Vector3(0, -1.1 * r, 0))
		_put(st, K511.rim(r, r * 0.04), at + Vector3(0, 0.1 * r, 0))
		_meshes[key] = st.commit()
	return _meshes[key]

static func steel() -> StandardMaterial3D:
	if _steel == null:
		_steel = StandardMaterial3D.new(); _steel.albedo_color = Color(0.2, 0.21, 0.25); _steel.metallic = 0.5; _steel.roughness = 0.5
		preload("res://scripts/level/metal507/metal507.gd").wear(_steel, 1.6)
	return _steel

## Dark grooves between the lens's ribs, over whatever colour and strength the light has.
static func _ribs(m: StandardMaterial3D) -> void:
	if m == null: return
	if _glow == null:
		var n := LENS.size()
		var img := Image.create(4, 256, false, Image.FORMAT_RGB8)
		for y in 256:
			var f := (y + 0.5) / 256.0 * n; var i := mini(int(f), n - 1)
			var v: float = lerpf(LENS[i][2], LENS[mini(i + 1, n - 1)][2], f - i)
			for x in 4: img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps(); _glow = ImageTexture.create_from_image(img)
	m.emission_texture = _glow; m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: m.albedo_texture = _glow

static func _wire(st: SurfaceTool, pts: Array, thick: float) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]; var b: Vector3 = pts[i + 1]; var y := (b - a).normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.FORWARD).normalized()
		var c := CylinderMesh.new(); c.top_radius = thick; c.bottom_radius = thick; c.height = a.distance_to(b) + thick; c.radial_segments = 8; c.rings = 1
		st.append_from(c, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at := Vector3.ZERO) -> void:
	st.append_from(part, 0, Transform3D(Basis.IDENTITY, at))
