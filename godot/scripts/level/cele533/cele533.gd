extends RefCounted
## cele533 (`--no-cele533` leaves it out; PC only): the small rewards up close. The scrap that spirals into a gun when it
## levels up was flat one-colour boxes, prisms and tubes round two plain balls: now bolted plates, cogs, bolts and brackets
## with light and shade, round a soft glow and a spark burst. The brass badge on a loot crate is a real cog (it was an
## eight-sided ring), and the fund's fireworks climb with a tail of sparks. Same sizes, places, colours and timing.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cele533") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _bits: Array = []
static var _mats := {}
static var _cogs := {}
static var _quad: QuadMesh
static var _soft: GradientTexture2D

## levelup_show's four bits: a plate, a cog, a bolt and a bracket, in the space of the old box, ring, tube and prism.
static func bits(old: Array) -> Array:
	if not ON: return old
	if _bits.is_empty():
		var plate := _tool(); _put(plate, D505.box(Vector3(0.16, 0.05, 0.24)))
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]: _put(plate, K511.tube(0.016, 0.018, 0.03), Vector3(x * 0.05, 0.032, z * 0.09))
		var bolt := _tool(); _put(bolt, _hex(0.085, 0.07), Vector3(0, 0.105, 0)); _put(bolt, K511.tube(0.045, 0.045, 0.21), Vector3(0, -0.035, 0))
		for i in 5: _put(bolt, K511.rim(0.045, 0.007), Vector3(0, -0.03 - i * 0.024, 0))
		var ell := _tool(); _put(ell, D505.box(Vector3(0.18, 0.035, 0.1)), Vector3(0, -0.07, 0)); _put(ell, D505.box(Vector3(0.035, 0.18, 0.1)), Vector3(-0.072, 0, 0))
		_put(ell, K511.tube(0.016, 0.018, 0.03), Vector3(0.045, -0.045, 0))
		_bits = [plate.commit(), cog(0.055, 0.135, 0.05, 8), bolt.commit(), ell.commit()]
	return _bits

static func mat(old: StandardMaterial3D, col: Color) -> Material:
	if not ON: return old
	var k := col.to_html()
	if not _mats.has(k):
		var m := ShaderMaterial.new(); m.shader = preload("res://shaders/cele533.gdshader"); m.set_shader_parameter("col", col.lightened(0.35)); _mats[k] = m
	return _mats[k]

## The glow at the gun while the scrap gathers, and the flash as it slams home: `ball` keeps its place, scale and fade.
static func glow(ball: MeshInstance3D, col: Color, burst: bool) -> void:
	if not ON: return
	if _quad == null: _quad = QuadMesh.new(); _quad.size = Vector2.ONE
	var tex: Texture2D = _dot()
	if burst: tex = load("res://textures/fx/spark516_%d.png" % (randi() % 4))
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true
	var e := 1.2 if burst else 1.8      # the flash is quick: no brighter than the white ball it replaces
	m.albedo_texture = tex; m.albedo_color = Color(col.r * e, col.g * e, col.b * e)
	ball.mesh = _quad; ball.material_override = m

## The crate's badge: `ring` was a torus squashed to a quarter of its height.
static func badge(ring: MeshInstance3D, size: float) -> void:
	if not ON: return
	ring.mesh = cog(size * 0.105, size * 0.2, size * 0.09, 10)
	if absf(ring.rotation.x) < 0.01: ring.rotation.x = PI / 2; ring.scale = Vector3(1, 0.25, 1)      # pick505's own cog stood upright already; this one lies flat, and stuck out of the crate like a shelf

## A tail behind a climbing firework.
static func rocket(ball: MeshInstance3D, col: Color) -> void:
	if not ON: return
	var c := CylinderMesh.new(); c.top_radius = 0.17; c.bottom_radius = 0.0; c.height = 2.6; c.radial_segments = 20; c.rings = 1; c.cap_top = false; c.cap_bottom = false
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/spark516_tail.gdshader"); m.set_shader_parameter("color", col); m.set_shader_parameter("energy", 2.5)
	m.set_shader_parameter("still", 1.0 if preload("res://scripts/level/a11y495/a11y495.gd").still678() else 0.0)     # i678
	var t := MeshInstance3D.new(); t.mesh = c; t.material_override = m; t.position.y = -1.3; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.add_child(t)

## A flat cog lying in XZ: hole radius, radius over the teeth, thickness.
static func cog(hole: float, r: float, h: float, teeth: int) -> Mesh:
	var key := "%.3f %.3f %.3f %d" % [hole, r, h, teeth]
	if _cogs.has(key): return _cogs[key]
	var st := _tool(); var n := teeth * 8; var root := lerpf(hole, r, 0.6); var y := h * 0.5; var bev := h * 0.18
	var out: Array[Vector2] = []; var ins: Array[Vector2] = []
	for i in n:
		var k: float = [1.0, 1.0, 1.0, 0.55, 0.0, 0.0, 0.0, 0.55][i % 8]
		var a := TAU * i / n; var d := Vector2(cos(a), sin(a))
		out.append(d * lerpf(root, r, k)); ins.append(d * hole)
	for i in n:
		var j := (i + 1) % n
		var oi := out[i]; var oj := out[j]; var ii := ins[i]; var ij := ins[j]
		var oi2 := oi * (1.0 - bev / oi.length()); var oj2 := oj * (1.0 - bev / oj.length())
		for s in [1.0, -1.0]:      # face, bevel
			_quad3(st, [_v(ii, y * s), _v(ij, y * s), _v(oj2, y * s), _v(oi2, y * s)], Vector3(0, s, 0))
			var mid := ((oi + oj) * 0.5).normalized()
			_quad3(st, [_v(oi2, y * s), _v(oj2, y * s), _v(oj, (y - bev) * s), _v(oi, (y - bev) * s)], Vector3(mid.x, s, mid.y).normalized())
		var e := oj - oi
		_quad3(st, [_v(oi, y - bev), _v(oj, y - bev), _v(oj, bev - y), _v(oi, bev - y)], Vector3(e.y, 0, -e.x).normalized())
		var c := -(ii + ij).normalized()
		_quad3(st, [_v(ii, y), _v(ij, y), _v(ij, -y), _v(ii, -y)], Vector3(c.x, 0, c.y))
	st.index()      # so it can be merged with other parts
	_cogs[key] = st.commit()
	return _cogs[key]

static func _hex(r: float, h: float) -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 6; c.rings = 1
	return c

static func _dot() -> Texture2D:
	if _soft == null:
		var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.22, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new(); _soft.gradient = g; _soft.width = 128; _soft.height = 128; _soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5); _soft.fill_to = Vector2(1.0, 0.5)
	return _soft

static func _v(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)

## Two triangles facing `n` whichever way the corners run.
static func _quad3(st: SurfaceTool, q: Array, n: Vector3) -> void:
	var flip: bool = (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0      # Godot's front faces run clockwise
	for i in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		st.set_normal(n); st.set_uv(Vector2(q[i].x, q[i].z)); st.add_vertex(q[i])

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at := Vector3.ZERO) -> void:
	st.append_from(part, 0, Transform3D(Basis.IDENTITY, at))
