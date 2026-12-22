extends RefCounted
## rock608 (`--no-rock608` leaves it out; PC only): the Market Terrace's sandstone (terrace/tkit.gd "rock" and "rock_dark") is
## laid stone: uneven beds with worn joints, cracks, grain and dust on the ledges, instead of soft blotches. The slabs of a
## cliff face are squarer inside the same box, so the wall behind no longer shows between them. Same places, sizes, the same
## two colours a stone, same colliders. Called from tkit.gd mat() and rock().
static var ON: bool = not OS.get_cmdline_user_args().has("--no-rock608") and preload("res://scripts/device.gd").tier() == "pc"
static var _slabs := {}

static func mat(hi: Color, lo: Color, name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://scripts/level/rock608/rock608.gdshader"); m.resource_name = name_
	m.set_shader_parameter("hi", hi); m.set_shader_parameter("lo", lo)
	return m

## the boulder `src` (unit size, round) pressed towards a box along the face and in height; its depth stays
static func slab(src: Mesh, kind: int) -> Mesh:
	if _slabs.has(kind): return _slabs[kind]
	var v: PackedVector3Array = src.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var x: Variant = src.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var box := src.get_aabb(); var mid := box.get_center(); var half := box.size * 0.5
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in (x.size() if x != null and x.size() > 0 else v.size()):
		var p := (v[x[i]] if x != null and x.size() > 0 else v[i]) - mid
		var q := Vector2(p.x / half.x, p.y / half.y); var r := q.length(); var side := maxf(absf(q.x), absf(q.y))
		if side > 0.001: q *= lerpf(1.0, r / side, 0.8 * smoothstep(0.25, 0.8, r))
		st.add_vertex(mid + Vector3(clampf(q.x, -1.0, 1.0) * half.x, clampf(q.y, -1.0, 1.0) * half.y, p.z))
	st.generate_normals()
	_slabs[kind] = st.commit()
	return _slabs[kind]
