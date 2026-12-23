extends RefCounted
## g743 (PC only, `--no-g743` = off): the ugliest spots left in a look round the whole level, put right. Same places, no new props.
##   ladder       the street life's stepladder (life43, 2 m from the plaza's checkpoint): its steps hung in the air behind the
##                legs. Now treads between two channel rails, a braced back frame, hinged spreaders and a cap with a rim.
##   butterflies  env422_air's garden set, always round Vesk there: flat paper cut-outs that turned with the camera and snapped
##                between open and shut. Now wing527's wings, flying the way they move and beating smoothly.
##   rock         what the raised decks stand on (g743_rock.gd): smooth eight-sided cones, a blank wall from the deck below.
##   tram         the tipped tram along the viaduct: tram600 gave its belly shapes, but all of it was one clean grey. Now each part
##                has its own paint, with rust, oil and dust (g743_iron.gdshader).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g743") and preload("res://scripts/device.gd").tier() == "pc"
static var _bfly: ArrayMesh
static var _bfly_mat: ShaderMaterial

# ---------------------------------------------------------------- the stepladder
const YELLOW := Color(0.88, 0.66, 0.17)
const ALU := Color(0.64, 0.66, 0.69)
const RUBBER := Color(0.13, 0.13, 0.15)
const TOP := 1.97           # the cap: whoever works up there stands on it (life.gd), so its height stays

## a bar from a to b, w wide (along x) and d deep
static func _bar(box: Callable, a: Vector3, b: Vector3, w: float, d: float, col: Color) -> void:
	var y := (b - a).normalized(); var x := (Vector3.RIGHT - y * y.x).normalized()
	if absf(y.x) > 0.95: x = Vector3.UP
	box.call(Vector3(w, a.distance_to(b), d), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), col)

## front = +z, about 2 m tall. `box(size, xf, colour)` and `cyl(radius, height, xf, colour)` are life513's
static func ladder(box: Callable, cyl: Callable) -> void:
	var across := Basis(Vector3.BACK, PI * 0.5)
	var front := func(y: float) -> float: return 0.62 - 0.4 * y / TOP
	var back := func(y: float) -> float: return -0.62 + 0.4 * y / TOP
	for s in [-1.0, 1.0]:
		# front rails: a channel, open to the inside
		var a := Vector3(s * 0.335, 0.03, front.call(0.03)); var b := Vector3(s * 0.335, 1.95, front.call(1.95))
		_bar(box, a, b, 0.018, 0.1, YELLOW)
		for e in [-0.043, 0.043]: _bar(box, a + Vector3(-s * 0.018, 0, e), b + Vector3(-s * 0.018, 0, e), 0.034, 0.014, YELLOW)
		box.call(Vector3(0.07, 0.07, 0.13), Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(s * 0.325, 0.035, front.call(0.035))), RUBBER)
		# back legs, slimmer
		_bar(box, Vector3(s * 0.3, 0.03, back.call(0.03)), Vector3(s * 0.3, 1.93, back.call(1.93)), 0.032, 0.05, YELLOW)
		box.call(Vector3(0.055, 0.06, 0.08), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(s * 0.3, 0.03, back.call(0.03))), RUBBER)
		# the spreader: two straps on a pin, a rivet at each end
		var f := Vector3(s * 0.352, 0.98, front.call(0.98)); var r := Vector3(s * 0.322, 0.98, back.call(0.98)); var m := (f + r) * 0.5 + Vector3(0, 0.035, 0)
		_bar(box, f, m, 0.008, 0.028, ALU); _bar(box, r, m, 0.008, 0.028, ALU)
		for q: Vector3 in [f, m, r]: cyl.call(0.014, 0.03, Transform3D(across, q), ALU.darkened(0.25))
		# the hinge plate under the cap
		box.call(Vector3(0.012, 0.13, 0.3), Transform3D(Basis.IDENTITY, Vector3(s * 0.352, 1.875, 0)), ALU)
		for z in [-0.11, 0.11]: cyl.call(0.016, 0.022, Transform3D(across, Vector3(s * 0.36, 1.87, z)), ALU.darkened(0.3))
	for i in 4:      # treads: a plate with a turned-down front lip, two dark grip strips, a bracket and rivets at each end
		var y := 0.33 + i * 0.4; var z: float = front.call(y)
		box.call(Vector3(0.63, 0.022, 0.2), Transform3D(Basis.IDENTITY, Vector3(0, y, z)), ALU)
		box.call(Vector3(0.63, 0.05, 0.014), Transform3D(Basis.IDENTITY, Vector3(0, y - 0.024, z + 0.094)), ALU)
		for k in [-0.05, 0.0, 0.05]: box.call(Vector3(0.56, 0.008, 0.026), Transform3D(Basis.IDENTITY, Vector3(0, y + 0.013, z + k)), RUBBER)
		for s in [-1.0, 1.0]:
			_bar(box, Vector3(s * 0.3, y - 0.1, front.call(y - 0.1)), Vector3(s * 0.2, y - 0.012, z), 0.012, 0.03, ALU.darkened(0.12))
			for e in [-0.022, 0.022]: cyl.call(0.011, 0.02, Transform3D(across, Vector3(s * 0.347, y, z + e)), ALU.darkened(0.25))
	for y in [0.33, 0.83, 1.4]:      # the back frame's bars and one long brace
		_bar(box, Vector3(-0.3, y, back.call(y)), Vector3(0.3, y, back.call(y)), 0.03, 0.022, YELLOW)
	_bar(box, Vector3(-0.29, 0.35, back.call(0.35) - 0.018), Vector3(0.29, 0.81, back.call(0.81) - 0.018), 0.022, 0.012, ALU)
	# the cap: a tray with a rim, a dark mat to stand on, a maker's stripe
	box.call(Vector3(0.8, 0.07, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, TOP, 0)), YELLOW)
	for s in [-1.0, 1.0]: box.call(Vector3(0.8, 0.02, 0.035), Transform3D(Basis.IDENTITY, Vector3(0, TOP + 0.036, s * 0.232)), YELLOW.lightened(0.12))
	for s in [-1.0, 1.0]: box.call(Vector3(0.035, 0.02, 0.5), Transform3D(Basis.IDENTITY, Vector3(s * 0.382, TOP + 0.036, 0)), YELLOW.lightened(0.12))
	for k in 5: box.call(Vector3(0.66, 0.008, 0.045), Transform3D(Basis.IDENTITY, Vector3(0, TOP + 0.036, -0.15 + k * 0.075)), RUBBER)
	box.call(Vector3(0.5, 0.036, 0.008), Transform3D(Basis.IDENTITY, Vector3(0, TOP - 0.002, 0.25)), RUBBER)

# ---------------------------------------------------------------- the garden butterflies
static func butterflies(p: CPUParticles3D) -> void:
	if not ON: return
	var W := load("res://scripts/level/wing527/wing527.gd")
	if not W.ON: return
	if _bfly == null:
		var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
		for part: Array in [[W._butterfly_wing(Color.WHITE, -1.0), 1.0], [W._butterfly_wing(Color.WHITE, 1.0), 1.0], [W.body(), 0.0]]:
			var a: Array = (part[0] as Mesh).surface_get_arrays(0); var at := v.size()
			v.append_array(a[Mesh.ARRAY_VERTEX]); n.append_array(a[Mesh.ARRAY_NORMAL]); c.append_array(a[Mesh.ARRAY_COLOR])
			for i: int in a[Mesh.ARRAY_INDEX]: ix.append(at + i)
			for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(): uv.append(Vector2(part[1], 0))
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix
		_bfly = ArrayMesh.new(); _bfly.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_bfly_mat = ShaderMaterial.new(); _bfly_mat.shader = load("res://shaders/g743_bfly.gdshader")
	p.mesh = _bfly; p.material_override = _bfly_mat
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)      # the shader turns it that way
	p.angle_min = 0.0; p.angle_max = 360.0            # only each one's place in the beat
	p.split_scale = false                              # the old beat was a stepped x scale

# ---------------------------------------------------------------- the tram's running gear
static var _iron: Array[ShaderMaterial] = []

static func tram(mesh: ArrayMesh, dark: int, steel: int) -> void:
	if not ON: return
	if _iron.is_empty():
		for i in 2:
			var m := ShaderMaterial.new(); m.shader = load("res://shaders/g743_iron.gdshader"); m.resource_name = "g743_iron%d" % i
			m.set_shader_parameter("bright", float(i))
			m.set_shader_parameter("worn", load("res://textures/worn_albedo.png")); m.set_shader_parameter("worn_rough", load("res://textures/worn_rough.png"))
			_iron.append(m)
	mesh.surface_set_material(dark, _iron[0]); mesh.surface_set_material(steel, _iron[1])
