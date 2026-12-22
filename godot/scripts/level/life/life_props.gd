extends RefCounted
## life43 props: tiny code-built props for the ambient life (cart, ladder, broom, rod, pet, hoist, flag, planks).
## Every prop is ONE mesh with vertex colours on ONE shared material (cached, built once on first use), so the
## whole system adds no textures, no per-prop materials and no instance uniforms. The flag cloth is a small
## vertex-wave shader (plain material uniforms, one material per colour).

const X513 := preload("res://scripts/level/life513/life513.gd")
const F690 := preload("res://scripts/level/flag690/flag690.gd")      # flags and their poles on PC
static var _mat: StandardMaterial3D
static var _meshes := {}
static var _flag_shader: Shader
static var _flag_mats := {}

static func mat() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.78
		preload("res://scripts/level/true583/true583.gd").std(_mat)
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat

## parts: [kind, size/params, Transform3D, Color] with kind "box" (Vector3 size), "cyl" (Vector3 radius, height, 0) or "ball" (Vector3 radius,0,0)
static func merged(key: String, parts: Array) -> ArrayMesh:
	if _meshes.has(key): return _meshes[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var src: Mesh
		var sz: Vector3 = p[1]
		match p[0]:
			"box":
				var b := BoxMesh.new(); b.size = sz; src = b
			"cyl":
				var c := CylinderMesh.new(); c.top_radius = sz.x; c.bottom_radius = sz.x; c.height = sz.y; c.radial_segments = 8; c.rings = 1; src = c
			_:
				var s := SphereMesh.new(); s.radius = sz.x; s.height = sz.x * 2.0; s.radial_segments = 10; s.rings = 5; src = s
		var arr: Array = src.get_mesh_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var xf: Transform3D = p[2]
		var col: Color = p[3]
		for i in ix:
			st.set_color(col); st.set_normal((xf.basis * ns[i]).normalized()); st.add_vertex(xf * vs[i])
	var m := st.commit()
	_meshes[key] = m
	return m

static func inst(key: String, parts: Array, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = X513.mesh(key, parts) if X513.on() else merged(key, parts)      # life513: the same parts, built finer on PC
	mi.material_override = mat()
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func T(pos: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), pos)

const WOOD := Color(0.62, 0.42, 0.24)
const DARK := Color(0.3, 0.22, 0.16)

## sky-bun cart: counter, buns, two wheels, pole (the awning is separate so it can flap). Front is +z.
static func cart() -> MeshInstance3D:
	var parts := [
		["box", Vector3(1.9, 0.12, 0.9), T(Vector3(0, 0.78, 0)), WOOD],
		["box", Vector3(1.9, 0.7, 0.9), T(Vector3(0, 0.4, 0)), Color(0.82, 0.3, 0.26)],
		["box", Vector3(1.96, 0.1, 0.96), T(Vector3(0, 0.1, 0)), DARK],
		["cyl", Vector3(0.34, 0.1, 0), T(Vector3(-1.0, 0.34, 0), Vector3(0, 0, PI / 2)), DARK],
		["cyl", Vector3(0.34, 0.1, 0), T(Vector3(1.0, 0.34, 0), Vector3(0, 0, PI / 2)), DARK],
		["cyl", Vector3(0.04, 2.0, 0), T(Vector3(-0.9, 1.7, -0.35)), WOOD],
		["cyl", Vector3(0.04, 2.0, 0), T(Vector3(0.9, 1.7, -0.35)), WOOD],
		["ball", Vector3(0.17, 0, 0), T(Vector3(-0.5, 0.96, 0.1)), Color(0.95, 0.72, 0.4)],
		["ball", Vector3(0.17, 0, 0), T(Vector3(-0.15, 0.96, 0.18)), Color(0.9, 0.62, 0.32)],
		["ball", Vector3(0.17, 0, 0), T(Vector3(0.2, 0.96, 0.08)), Color(0.95, 0.72, 0.4)],
		["ball", Vector3(0.17, 0, 0), T(Vector3(0.55, 0.96, 0.16)), Color(0.9, 0.62, 0.32)],
	]
	return inst("cart", parts)

static func awning() -> MeshInstance3D:
	var parts := []
	for i in 6:
		var c := Color(1.0, 0.96, 0.85) if i % 2 == 0 else Color(0.86, 0.2, 0.22)
		parts.append(["box", Vector3(0.4, 0.07, 1.6), T(Vector3(-1.0 + i * 0.4, 0, 0)), c])
		parts.append(["box", Vector3(0.4, 0.22, 0.06), T(Vector3(-1.0 + i * 0.4, -0.1, 0.8)), c])
	return inst("awning", parts, false)

static func broom() -> MeshInstance3D:
	var parts := [
		["cyl", Vector3(0.025, 1.5, 0), T(Vector3(0, 0.7, 0)), WOOD],
		["box", Vector3(0.42, 0.12, 0.14), T(Vector3(0, -0.04, 0)), Color(0.85, 0.7, 0.3)],
		["box", Vector3(0.42, 0.14, 0.08), T(Vector3(0, 0.07, 0)), DARK],
	]
	return inst("broom", parts, false)

## an A-frame step ladder, 2.0 m tall; the stand-on step is at y = 1.55. Front is +z.
static func ladder() -> MeshInstance3D:
	var parts := []
	for s in [-1, 1]:
		for x in [-0.32, 0.32]:
			parts.append(["box", Vector3(0.06, 2.05, 0.06), T(Vector3(x, 1.0, s * 0.45), Vector3(-s * 0.2, 0, 0)), Color(0.9, 0.7, 0.2)])
	for k in 5:
		var y := 0.25 + k * 0.4
		parts.append(["box", Vector3(0.66, 0.05, 0.3), T(Vector3(0, y, 0.45 - y * 0.225)), WOOD])
	parts.append(["box", Vector3(0.8, 0.07, 0.5), T(Vector3(0, 1.97, 0)), Color(0.9, 0.7, 0.2)])
	return inst("ladder", parts)

static func rod() -> MeshInstance3D:
	return inst("rod", [["cyl", Vector3(0.018, 2.0, 0), T(Vector3(0, 0, -1.0), Vector3(PI / 2, 0, 0)), DARK]], false)

static func line() -> MeshInstance3D:
	return inst("line", [["box", Vector3(0.012, 2.4, 0.012), T(Vector3(0, -1.2, 0)), Color(0.9, 0.9, 0.85)],
		["ball", Vector3(0.07, 0, 0), T(Vector3(0, -2.4, 0)), Color(0.95, 0.3, 0.25)]], false)

static func bucket() -> MeshInstance3D:
	return inst("bucket", [["cyl", Vector3(0.2, 0.34, 0), T(Vector3(0, 0.17, 0)), Color(0.35, 0.5, 0.62)],
		["ball", Vector3(0.07, 0, 0), T(Vector3(0.05, 0.36, 0.03)), Color(0.9, 0.55, 0.35)]])

## the pet: a round little sky-hound, nose toward +z
static func pet() -> MeshInstance3D:
	var c := Color(0.92, 0.62, 0.3)
	var parts := [
		["ball", Vector3(0.26, 0, 0), T(Vector3(0, 0.3, -0.05), Vector3.ZERO), c],
		["ball", Vector3(0.18, 0, 0), T(Vector3(0, 0.46, 0.27)), c],
		["ball", Vector3(0.07, 0, 0), T(Vector3(0, 0.43, 0.44)), Color(0.25, 0.16, 0.12)],
		["box", Vector3(0.07, 0.2, 0.1), T(Vector3(-0.13, 0.6, 0.23), Vector3(0, 0, 0.3)), Color(0.6, 0.36, 0.2)],
		["box", Vector3(0.07, 0.2, 0.1), T(Vector3(0.13, 0.6, 0.23), Vector3(0, 0, -0.3)), Color(0.6, 0.36, 0.2)],
		["cyl", Vector3(0.05, 0.12, 0), T(Vector3(-0.12, 0.08, 0.1)), Color(0.6, 0.36, 0.2)],
		["cyl", Vector3(0.05, 0.12, 0), T(Vector3(0.12, 0.08, 0.1)), Color(0.6, 0.36, 0.2)],
		["cyl", Vector3(0.05, 0.12, 0), T(Vector3(-0.12, 0.08, -0.22)), Color(0.6, 0.36, 0.2)],
		["cyl", Vector3(0.05, 0.12, 0), T(Vector3(0.12, 0.08, -0.22)), Color(0.6, 0.36, 0.2)],
	]
	return inst("pet", parts)

static func tail() -> MeshInstance3D:
	return inst("pet_tail", [["cyl", Vector3(0.04, 0.3, 0), T(Vector3(0, 0.12, 0), Vector3(0.3, 0, 0)), Color(0.92, 0.62, 0.3)]], false)

static func plank() -> MeshInstance3D:
	return inst("plank", [["box", Vector3(1.3, 0.08, 1.0), T(Vector3.ZERO), WOOD],
		["box", Vector3(0.06, 0.5, 1.0), T(Vector3(-0.62, 0.25, 0)), DARK], ["box", Vector3(0.06, 0.5, 1.0), T(Vector3(0.62, 0.25, 0)), DARK]])

## hoist: a short mast with a slanted boom (boom points along -z from the pivot at y = 4.2)
static func hoist_mast() -> MeshInstance3D:
	return inst("hoist_mast", [["box", Vector3(1.3, 0.5, 1.3), T(Vector3(0, 0.25, 0)), Color(0.35, 0.38, 0.42)],
		["cyl", Vector3(0.16, 4.2, 0), T(Vector3(0, 2.3, 0)), Color(0.92, 0.7, 0.18)]])

static func hoist_boom() -> MeshInstance3D:
	return inst("hoist_boom", [["box", Vector3(0.2, 0.2, 4.6), T(Vector3(0, 0, -2.0)), Color(0.92, 0.7, 0.18)],
		["box", Vector3(0.08, 0.08, 4.0), T(Vector3(0, 0.5, -1.2), Vector3(0.12, 0, 0)), Color(0.3, 0.3, 0.32)],
		["ball", Vector3(0.22, 0, 0), T(Vector3(0, 0, 0)), Color(0.35, 0.38, 0.42)]], false)

static func rope(h: float) -> MeshInstance3D:
	return inst("rope", [["box", Vector3(0.04, 1.0, 0.04), T(Vector3(0, -0.5, 0)), Color(0.25, 0.2, 0.15)]], false)

static func pole() -> MeshInstance3D:
	if F690.ON: return F690.pole()
	return inst("flagpole", [["cyl", Vector3(0.05, 3.6, 0), T(Vector3(0, 1.8, 0)), Color(0.85, 0.85, 0.88)],
		["ball", Vector3(0.1, 0, 0), T(Vector3(0, 3.65, 0)), Color(0.95, 0.8, 0.3)]], false)

const FLAG_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 col : source_color = vec4(0.9, 0.3, 0.25, 1.0);
uniform vec4 col2 : source_color = vec4(1.0, 0.95, 0.8, 1.0);
void vertex() {
	float k = clamp(UV.x, 0.0, 1.0);
	float ph = NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.5;
	VERTEX.z += sin(TIME * 5.0 - UV.x * 7.0 + ph) * 0.16 * k;
	VERTEX.y += sin(TIME * 3.3 - UV.x * 5.0 + ph) * 0.05 * k;
}
void fragment() {
	ALBEDO = mix(col.rgb, col2.rgb, step(0.62, UV.y) * step(UV.y, 0.8));
	ROUGHNESS = 0.9;
}
"""

static func flag_mat(c: Color) -> ShaderMaterial:
	var k := c.to_html()
	if _flag_mats.has(k): return _flag_mats[k]
	if _flag_shader == null:
		_flag_shader = Shader.new(); _flag_shader.code = FLAG_SHADER
		preload("res://scripts/level/o618/once618.gd").ready(_flag_shader)      # o618: the shared wind from the start
	var m := ShaderMaterial.new(); m.shader = _flag_shader
	m.set_shader_parameter("col", c); m.set_shader_parameter("col2", c.lightened(0.7))
	_flag_mats[k] = m
	return m

## `hang`: the cloth hangs from a line by its top edge
static func flag(c: Color, hang := false) -> MeshInstance3D:
	if F690.ON: return F690.flag(c, hang)
	if not _meshes.has("flag"):
		var pm := PlaneMesh.new(); pm.size = Vector2(1.3, 0.8); pm.subdivide_width = 8; pm.subdivide_depth = 1
		pm.orientation = PlaneMesh.FACE_Z
		_meshes["flag"] = pm
	var mi := MeshInstance3D.new(); mi.mesh = _meshes["flag"]; mi.material_override = flag_mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
