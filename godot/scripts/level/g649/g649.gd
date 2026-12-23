extends RefCounted
## g649 (`--no-g649` leaves it out; PC only): Dodger holds up at arm's length. Same model, size, colours and moods; the eye, its
## colour and its light are untouched. Worked out from the look Spencer picked (jets J1, eye K1).
##  - shell: his paint was one even gloss and its chips were painted dots. Satin paint, bare metal in the chips, hairline scratches,
##    dirt round the eye's housing, the axles and the nozzles (textures/dodger649_*, art/dodger649.py, from his own texture set)
##  - lids: the plain half balls get the worn finish, a rolled lip and two pressed lines
##  - jets: the flames were two flat-looking cones, 3 cm beside their nozzles; now a soft plume with tongues, and a hot ring in the nozzle
const TEX := "res://textures/dodger649_%s.png"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g649") and preload("res://scripts/device.gd").tier() == "pc"
const G846 := preload("res://scripts/level/g846/g846.gd")      # his finish sharper still, its own lid set
static var _shell: StandardMaterial3D
static var _lid: ArrayMesh
static var _plume: Array[ArrayMesh] = []
static var _ring: ArrayMesh
static var _hot: ShaderMaterial

## called by drone_actor.gd once his parts stand
static func dress(a: Node3D) -> void:
	if not ON: return
	_body(a); _lids(a); _jets(a)

static func _body(a: Node3D) -> void:
	var body: Node = a.model.get_node_or_null("DodgerBody")
	if body == null: return
	for c in body.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if _shell == null:
			var src := mi.get_active_material(0) as StandardMaterial3D
			if src == null: return
			_shell = src.duplicate()
			var tex: String = G846.TEX if G846.ON else TEX
			_shell.albedo_texture = load(tex % "albedo")
			var orm: Texture2D = load(tex % "orm")
			_shell.roughness_texture = orm; _shell.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; _shell.roughness = 1.0
			_shell.metallic_texture = orm; _shell.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; _shell.metallic = 1.0
			_shell.normal_texture = load(tex % "normal")
			_shell.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mi.set_surface_override_material(0, _shell)

static func _lids(a: Node3D) -> void:
	var r: float = a.LID_R
	if _lid == null:      # the old half ball's size: a rolled lip at the edge, two pressed lines above it
		var line: Array[Vector2] = [Vector2(r - 0.010, 0.006), Vector2(r - 0.009, -0.001), Vector2(r - 0.004, -0.003), Vector2(r + 0.001, 0.0), Vector2(r + 0.002, 0.005), Vector2(r - 0.0005, 0.009)]
		for i in range(1, 25):
			var t := PI * 0.5 * i / 24.0
			var q := r - (0.0016 if i == 7 or i == 13 else 0.0)
			line.append(Vector2(q * cos(t), q * sin(t)) if t < 1.57 else Vector2(0, r))
		_lid = G846.with_tangents(_turn(line, 40)) if G846.ON else _turn(line, 40)
	for mi: MeshInstance3D in [a.lid_top, a.lid_bot]:
		mi.mesh = _lid
		var m := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		if G846.ON: G846.lid(m)
		else: preload("res://scripts/level/metal507/metal507.gd").wear(m, 3.0)
		mi.material_override = m

static func _jets(a: Node3D) -> void:
	if _plume.is_empty():
		for k: Vector2 in [Vector2(0.05, 0.19), Vector2(0.03, 0.11)]:      # as wide as the nozzle's mouth, a little belly, a point
			var line: Array[Vector2] = []
			for i in 13:
				var t := i / 12.0
				line.append(Vector2(k.x * (1.0 + 0.16 * sin(PI * minf(t * 2.2, 1.0))) * pow(1.0 - t, 0.62), -k.y * t))
			line.reverse()
			_plume.append(_turn(line, 24))
		_ring = _turn([Vector2(0, -0.002), Vector2(0.050, -0.002)] as Array[Vector2], 24)
	a.jet_mats.clear()
	for i: int in a.jets.size():
		var mi := (a.jets[i] as Node3D).get_child(0) as MeshInstance3D
		var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/g649/plume.gdshader")
		var core: bool = i % 2 == 1
		m.set_shader_parameter("color", Color(0.45, 0.9, 1.0) if core else Color(0.1, 0.45, 1.0))
		m.set_shader_parameter("len", 0.11 if core else 0.19); m.set_shader_parameter("core", 1.0 if core else 0.0); m.set_shader_parameter("ph", i * 1.7)
		mi.mesh = _plume[i % 2]; mi.position = Vector3.ZERO; mi.material_override = m
		a.jet_mats.append(m)
	for h: Node3D in a._jet_holders:
		h.position = Vector3(0.452 * signf(h.position.x), -0.276, -0.0095)      # the middle of the nozzle's mouth
		var g := MeshInstance3D.new(); g.name = "Mouth649"; g.mesh = _ring
		if _hot == null: _hot = ShaderMaterial.new(); _hot.shader = preload("res://scripts/level/g649/mouth.gdshader")
		g.material_override = _hot; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.get_child(0).add_child(g)      # (goes out with the flame)

## a turned shape round y; the outline runs from the open edge up to the axis, its outside on the right of the way it runs
static func _turn(line: Array[Vector2], sides: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nr: Array[Vector2] = []
	for i in line.size():
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized(); nr.append(Vector2(d.y, -d.x))
	for i in line.size():
		for s in sides + 1:
			var a := TAU * s / sides
			st.set_normal(Vector3(nr[i].x * sin(a), nr[i].y, nr[i].x * cos(a))); st.set_uv(Vector2(float(s) / sides, float(i) / (line.size() - 1)))
			st.add_vertex(Vector3(line[i].x * sin(a), line[i].y, line[i].x * cos(a)))
	var w := sides + 1
	for i in line.size() - 1: for s in sides:
		var q := i * w + s
		for k: int in [q, q + w, q + 1, q + 1, q + w, q + w + 1]: st.add_index(k)
	return st.commit()
