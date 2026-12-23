extends RefCounted
## evac525 (`--no-evac525` leaves it out; PC only): the evacuation shuttle at Pier A (panic/evac.gd) flew on two plain
## glowing balls, each 1.8 m across, and its bridge was a slab with square rods. Each ball is now an engine bell with a
## lit throat and a flame under it, no wider than the ball, that swells at take-off just as the ball did; the bridge has
## tread bars, a kerb and round rails. Same places, colours, flight and timing; the bridge still can't be walked on.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-evac525") and preload("res://scripts/device.gd").tier() == "pc"
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
static var _kept := {}

## One engine at `at` under `ship`. Returns the part evac.gd swells (the flame and the lit throat).
static func engine(ship: Node3D, at: Vector3, glow: Material) -> Node3D:
	if _kept.is_empty(): _build()
	var bell := MeshInstance3D.new(); bell.mesh = _kept.bell; bell.position = at; ship.add_child(bell)
	var hot := Node3D.new(); hot.position = at + Vector3(0, -0.36, 0); ship.add_child(hot)
	for d in [[_kept.throat, glow], [_kept.flame, _kept.fire]]:
		var mi := MeshInstance3D.new(); mi.mesh = d[0]; mi.material_override = d[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hot.add_child(mi)
	return hot

static func _build() -> void:
	var steel := _steel(Color(0.24, 0.26, 0.3)); var brass := _steel(Color(0.72, 0.5, 0.22))
	var st := _tool(); var m := ArrayMesh.new()
	# the bell: hollow, throat inside, flared to the mouth at the bottom; hoops round it
	_put(st, K511._lathe([Vector2(0, 0.62), Vector2(0.5, 0.62), Vector2(0.56, 0.56), Vector2(0.58, 0.3), Vector2(0.7, -0.05), Vector2(0.88, -0.42),
		Vector2(0.9, -0.5), Vector2(0.84, -0.5), Vector2(0.8, -0.42), Vector2(0.64, -0.12), Vector2(0, -0.1)] as Array[Vector2]), Vector3.ZERO)
	_put(st, K511.tube(0.34, 0.42, 1.9), Vector3(0, 1.45, 0))      # the leg that carries it, up into the hull
	st.commit(m); m.surface_set_material(0, steel)
	st = _tool()
	for d in [[0.6, 0.28, 0.035], [0.725, -0.08, 0.03], [0.885, -0.46, 0.035]]: _put(st, K511.rim(d[0], d[2]), Vector3(0, d[1], 0))
	for k in 8:
		var a := TAU * k / 8
		st.append_from(D505.box(Vector3(0.05, 0.52, 0.06)), 0, Transform3D(Basis.from_euler(Vector3(-0.42, a, 0)), Vector3(sin(a) * 0.79, -0.18, cos(a) * 0.79)))
	st.commit(m); m.surface_set_material(1, brass)
	_kept.bell = m
	_kept.throat = K511.tube(0.36, 0.36, 0.05)
	var cone := CylinderMesh.new(); cone.top_radius = 0.66; cone.bottom_radius = 0.08; cone.height = 2.4; cone.radial_segments = 32; cone.rings = 8
	cone.cap_top = false; cone.cap_bottom = false
	var arr := cone.get_mesh_arrays(); var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]; var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size(): uv[i].y = clampf(0.5 - v[i].y / 2.4, 0.0, 1.0); v[i].y -= 1.2
	arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TANGENT] = null
	var f := ArrayMesh.new(); f.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _kept.flame = f
	var fire := ShaderMaterial.new(); fire.shader = preload("res://scripts/level/g964/g964.gd").engine(load("res://shaders/evac525.gdshader")); _kept.fire = fire

## The bridge under `bridge`, `span` long toward -Z, walkway at y 0, rails at 0.9.
static func ramp(bridge: Node3D, span: float, deck: Material, rail: Material) -> void:
	var dark := _steel(Color(0.24, 0.26, 0.3))
	var a := _tool(); var b := _tool(); var c := _tool()
	_put(a, D505.box(Vector3(1.8, 0.14, span)), Vector3(0, -0.09, -span / 2))
	for i in int(span / 0.3): _put(c, D505.box(Vector3(1.5, 0.025, 0.05)), Vector3(0, -0.012, -0.2 - i * 0.3))
	for x in [-1.0, 1.0]:
		_put(c, D505.box(Vector3(0.09, 0.2, span)), Vector3(x * 0.9, -0.06, -span / 2))
		for y in [0.9, 0.48]: b.append_from(K511.tube(0.034 if y > 0.6 else 0.022, 0.034 if y > 0.6 else 0.022, span), 0, Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(x * 0.9, y, -span / 2)))
		for k in 4:
			var z := -span * (k + 0.5) / 4
			_put(b, K511.tube(0.028, 0.028, 0.88), Vector3(x * 0.9, 0.46, z)); _put(c, K511.tube(0.06, 0.07, 0.05), Vector3(x * 0.9, 0.05, z))
	for d in [[a, deck], [b, rail], [c, dark]]:
		var mi := MeshInstance3D.new(); mi.mesh = (d[0] as SurfaceTool).commit(); mi.material_override = d[1]; bridge.add_child(mi)

static func _steel(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = 0.6; m.roughness = 0.45
	preload("res://scripts/level/metal507/metal507.gd").wear(m, 1.2)
	return m

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at: Vector3) -> void:
	st.append_from(part, 0, Transform3D(Basis.IDENTITY, at))
