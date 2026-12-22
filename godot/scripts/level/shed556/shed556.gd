extends RefCounted
## shed556 (`--no-shed556` = off; PC only, nothing changes on phones or the web): the two warehouses along the docks plaza
## (models/dockskit/dk_wh_front_a.glb Gullwing Freight, dk_wh_front_b.glb Nimbus Cold Store).
## They were only fronts: from Pier A's bridge, the lift side or behind, a thin blank wall held up a roof edge with nothing under it.
## They now have side walls and a back under the roof that was already there, on the base that was already there. The walls are lapped
## painted boards with nails, wear and grime, the back has a loading door and a hoist hatch, the roof
## has seams, and the gable no longer pokes through the roof in steps.
## Same place, size and colours. Nobody can stand there and nothing here is solid, before or after.
## Called from routes_look.gd kit() with the names the surfaces had in the model.
const Device := preload("res://scripts/device.gd")
const WALLS := { "dk_wh_front_a.glb": "k_paint_3f7f86", "dk_wh_front_b.glb": "k_paint_b5563a" }
const ROOF := "k_paint_24405e"
const HALF := 4.9                  # side walls stand at x +-4.9
const BACK := -2.95                # the back wall; the roof reaches to z -3.3, the base to z -3.0
const EAVE := 7.76                 # under the roof at the side walls and at the ridge
const RIDGE := 10.24
const SLOPE := 0.508
static var ON: bool = not OS.get_cmdline_user_args().has("--no-shed556")

static func kit(path: String, am: ArrayMesh, names: Array) -> void:
	var wall: String = WALLS.get(path.get_file(), "")
	if not ON or wall == "" or Device.tier() != "pc" or Device.lite(): return
	var at := names.find(wall)
	if at < 0 or at >= am.get_surface_count(): return
	var parts := []
	for i in am.get_surface_count(): parts.append([am.surface_get_arrays(i), am.surface_get_material(i)])
	parts[at] = [_closed(am, at), _mat(wall, 0)]
	var rf := names.find(ROOF)
	if rf >= 0 and rf < parts.size(): parts[rf][1] = _mat(ROOF, 1)
	am.clear_surfaces()
	for q in parts:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[0]); am.surface_set_material(am.get_surface_count() - 1, q[1])

static func _mat(name_: String, part: int) -> ShaderMaterial:
	var c := Color(name_.get_slice("_", 2))
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/shed556/shed556.gdshader")
	m.resource_name = name_
	m.set_shader_parameter("base", Vector3(c.r, c.g, c.b)); m.set_shader_parameter("part", part)
	return m

## the front wall's own triangles plus two side walls and a gabled back
static func _closed(am: ArrayMesh, at: int) -> Array:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(am, at, Transform3D.IDENTITY); st.deindex()
	var add := func(pts: Array, n: Vector3) -> void:
		for k in range(1, pts.size() - 1):
			var tri := [pts[0], pts[k], pts[k + 1]]
			if ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).dot(n) > 0.0: tri.reverse()      # front faces run clockwise
			for p: Vector3 in tri: st.set_normal(n); st.set_uv(Vector2(p.x + p.z, p.y)); st.add_vertex(p)
	for s: float in [-1.0, 1.0]:
		add.call([Vector3(s * HALF, 0, -0.3), Vector3(s * HALF, 0, BACK), Vector3(s * HALF, EAVE, BACK), Vector3(s * HALF, EAVE, -0.3)], Vector3(s, 0, 0))
	add.call([Vector3(0, 0, BACK), Vector3(-HALF, 0, BACK), Vector3(-HALF, EAVE, BACK), Vector3(0, RIDGE, BACK), Vector3(HALF, EAVE, BACK), Vector3(HALF, 0, BACK)], Vector3(0, 0, -1))
	var a := st.commit_to_arrays(); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for j in vs.size():                              # the gable was stacked boxes whose corners stuck out over the roof
		var v := vs[j]
		if v.y <= EAVE: continue
		v.y = minf(v.y, RIDGE); v.x = clampf(v.x, -(RIDGE - v.y) / SLOPE, (RIDGE - v.y) / SLOPE)
		vs[j] = v
	a[Mesh.ARRAY_VERTEX] = vs
	return a
