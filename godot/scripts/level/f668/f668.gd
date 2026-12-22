extends RefCounted
## f668 (`--no-f668` leaves it out; PC only): the two open corners at the back of the Crane Bot's arena read right. Each is a
## floodlight pole 0.3 m from the railing. The gap itself showed, but the thing beside it didn't:
##   - the solid part (a 9 m post, measured from the lamp's whole model) stands 0.35 m in front of the drawn pole, so Vesk
##     stopped against nothing. A switch cabinet on a low plinth now stands exactly there, and the pole stands on the same plinth.
##   - the glowing seam along the back edge ran straight through both poles. It stops at the plinths now.
## Nothing solid moved: the gaps are as wide as before (stuck497 leaves them open on purpose).
const D505 := preload("res://scripts/level/debris505/debris505.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f668") and preload("res://scripts/device.gd").tier() == "pc"
const SEAM := [[-20.0, -17.68], [-16.72, 16.72], [17.68, 20.0]]      # the seam's pieces, x from the arena's middle
const POLES := [Vector3(17.0, 0, -16.2), Vector3(-17.0, 0, -16.2)]   # the towers (areas/yard.gd), from the arena's middle
static var _mesh: ArrayMesh

## The plinth and cabinet go under the tower's own node, so the camera hides them with the pole.
static func feet(L: Node3D, c: Vector3) -> void:
	for p: Vector3 in POLES:
		for f in L.find_children("*", "StaticBody3D", true, false):
			var h := f.get_parent() as Node3D
			if h == null or h == L or h.global_position.distance_to(c + p) > 0.3 or h.has_meta("f668"): continue
			h.set_meta("f668", true)
			var mi := MeshInstance3D.new(); mi.name = "F668Cabinet"; mi.mesh = _build()
			h.add_child(mi)
			break

static func _mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = metal; m.roughness = rough
	preload("res://scripts/level/metal507/metal507.gd").wear(m, 0.9)
	return m

## In the tower's space: the solid post is 0.59 x 0.46 m round the origin, the pole stands 0.36 m behind it (-z), the light looks along +z.
static func _build() -> ArrayMesh:
	if _mesh: return _mesh
	var dark := _tool(); var paint := _tool(); var bright := _tool()
	_box(dark, Vector3(0.66, 0.1, 0.78), Vector3(0, 0.05, -0.15), 0.02)          # plinth
	_box(paint, Vector3(0.56, 0.96, 0.4), Vector3(0, 0.58, 0.005), 0.018)        # cabinet
	_box(dark, Vector3(0.6, 0.045, 0.45), Vector3(0, 1.08, 0.005), 0.014)      # its rain lid
	_box(dark, Vector3(0.4, 0.78, 0.018), Vector3(0, 0.58, 0.208), 0.006)       # door
	for i in 4: _box(paint, Vector3(0.24, 0.016, 0.012), Vector3(-0.03, 0.78 + i * 0.045, 0.221), 0.004)      # vent slats
	_box(bright, Vector3(0.022, 0.15, 0.024), Vector3(0.15, 0.52, 0.228), 0.006)      # handle
	for y in [0.3, 0.86]: _box(bright, Vector3(0.02, 0.08, 0.026), Vector3(-0.2, y, 0.213), 0.005)      # hinges
	_box(dark, Vector3(0.07, 0.07, 0.16), Vector3(0.053, 0.86, -0.245), 0.012)     # cable duct to the pole
	for x in [-0.25, 0.25]:
		for z in [-0.48, 0.0]: D505._add_bolt(bright, Vector3(x * 1.08, 0.1, z), 0.022, 0.018, Vector3.UP)
	_mesh = ArrayMesh.new()
	for e in [[dark, _mat(Color(0.17, 0.175, 0.19), 0.45, 0.5)], [paint, _mat(Color(0.62, 0.42, 0.12), 0.1, 0.5)], [bright, _mat(Color(0.62, 0.64, 0.68), 0.85, 0.35)]]:
		(e[0] as SurfaceTool).commit(_mesh); _mesh.surface_set_material(_mesh.get_surface_count() - 1, e[1])
	return _mesh

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _box(st: SurfaceTool, sz: Vector3, at: Vector3, bev: float) -> void:
	D505._add_box(st, sz, Transform3D(Basis.IDENTITY, at), bev)
