extends RefCounted
## rig514 (`--no-rig514` leaves it out; PC only): the outriggers the Crane Bot props itself on in phase 2 were three plain
## boxes each. Each is now a jack: a chrome ram in a painted sleeve with red collars, a ribbed foot plate on a ball joint
## and a bolted beam into the hull, in metal507's worn paint. Same size, place and motion; they never had collision.
## The jib's mount on the cab roof (what is left when it tears the jib off) was one black box: now a bolted hinge bracket.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-rig514") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _meshes := {}      # side (-1 left, 1 right) -> mesh
static var _mats: Array[StandardMaterial3D] = []

## Fill `o`, one outrigger whose foot stands at its origin; the hull is towards -`side` on x.
static func build(o: Node3D, side: float) -> void:
	if not _meshes.has(side): _meshes[side] = _mesh(side)
	var mi := MeshInstance3D.new(); mi.name = "Rig514"; mi.mesh = _meshes[side]
	o.add_child(mi)

## The jib mount, in the old box's space (1 x 0.5 x 0.5 m round `o`'s origin).
static func mount(o: Node3D) -> void:
	if not _meshes.has(0.0):
		var paint := _tool(); var dark := _tool(); var chrome := _tool(); var red := _tool()
		_put(dark, D505.box(Vector3(1.0, 0.1, 0.5)), Vector3(0, -0.2, 0))
		for x in [-1.0, 1.0]:
			_put(paint, D505.box(Vector3(0.09, 0.3, 0.42)), Vector3(x * 0.4, -0.02, 0))
			_put(paint, K511.tube(0.13, 0.13, 0.09), Vector3(x * 0.4, 0.12, 0), Vector3(0, 0, PI / 2))
			_put(red, K511.tube(0.085, 0.085, 0.06), Vector3(x * 0.47, 0.12, 0), Vector3(0, 0, PI / 2))
			_put(dark, D505.box(Vector3(0.06, 0.22, 0.34)), Vector3(x * 0.17, -0.06, 0))
			for z in [-0.18, 0.18]: _put(chrome, K511.tube(0.03, 0.03, 0.04), Vector3(x * 0.28, -0.14, z))
		_put(chrome, K511.tube(0.055, 0.055, 0.98), Vector3(0, 0.12, 0), Vector3(0, 0, PI / 2))
		_meshes[0.0] = _join([paint, dark, chrome, red])
	var mi := MeshInstance3D.new(); mi.name = "Rig514Mount"; mi.mesh = _meshes[0.0]
	o.add_child(mi)

static func _mesh(side: float) -> ArrayMesh:
	var paint := _tool(); var dark := _tool(); var chrome := _tool(); var red := _tool()
	# foot: a wide plate, a smaller one on it, four ribs up to the joint
	_put(dark, D505.box(Vector3(1.0, 0.09, 1.0)), Vector3(0, 0.055, 0))
	_put(dark, D505.box(Vector3(0.66, 0.08, 0.66)), Vector3(0, 0.13, 0))
	for k in 4:
		var a := PI / 4 + k * PI / 2
		_put(dark, D505.box(Vector3(0.05, 0.13, 0.3)), Vector3(sin(a) * 0.27, 0.2, cos(a) * 0.27), Vector3(0, a, 0))
		_put(chrome, K511.tube(0.045, 0.045, 0.05), Vector3(sin(a) * 0.6, 0.11, cos(a) * 0.6))
	_put(dark, K511.tube(0.13, 0.19, 0.16), Vector3(0, 0.24, 0))
	# jack: chrome ram, sleeve, collars, cap
	_put(chrome, K511.tube(0.1, 0.1, 0.5), Vector3(0, 0.46, 0))
	_put(paint, D505.box(Vector3(0.33, 0.66, 0.33)), Vector3(0, 0.87, 0))
	for y in [0.56, 1.17]: _put(red, D505.box(Vector3(0.39, 0.08, 0.39)), Vector3(0, y, 0))
	_put(dark, K511.tube(0.1, 0.12, 0.07), Vector3(0, 1.24, 0))
	# beam into the hull, with a sleeve plate and bolts on both faces
	_put(paint, D505.box(Vector3(1.05, 0.25, 0.27)), Vector3(-side * 0.68, 1.02, 0))
	_put(red, D505.box(Vector3(0.1, 0.31, 0.33)), Vector3(-side * 0.98, 1.02, 0))
	for z in [-1.0, 1.0]:
		_put(dark, D505.box(Vector3(0.36, 0.17, 0.03)), Vector3(-side * 0.42, 1.02, z * 0.145))
		for x in [0.3, 0.54]: _put(chrome, K511.tube(0.028, 0.028, 0.03), Vector3(-side * x, 1.02, z * 0.17), Vector3(PI / 2, 0, 0))
	return _join([paint, dark, chrome, red])

## One mesh, one surface per finish: worn yellow paint, dark steel, bare chrome, worn red paint.
static func _join(parts: Array) -> ArrayMesh:
	if _mats.is_empty():
		_mats = [_mat(Color(0.93, 0.62, 0.12), 0.25, 0.5, true), _mat(Color(0.2, 0.21, 0.25), 0.5, 0.5, true), _mat(Color(0.8, 0.82, 0.85), 1.0, 0.22, false), _mat(Color(0.75, 0.13, 0.1), 0.25, 0.5, true)]
	var m := ArrayMesh.new(); var i := 0
	for st in parts:
		st.commit(m); m.surface_set_material(i, _mats[i]); i += 1
	return m

static func _mat(c: Color, metal: float, rough: float, worn: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough
	if worn: preload("res://scripts/level/metal507/metal507.gd").wear(m, 1.6)
	return m

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at: Vector3, rot := Vector3.ZERO) -> void:
	st.append_from(part, 0, Transform3D(Basis.from_euler(rot), at))
