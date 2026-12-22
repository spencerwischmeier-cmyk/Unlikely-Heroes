extends RefCounted
## f668 (`--no-f668` leaves it out; PC only): the two open corners at the back of the Crane Bot's arena read right. Each is a
## floodlight tower close to the railing. The gap itself showed, but the tower beside it didn't:
##   - its solid post (0.59 x 0.46 m, put in the middle of the lamp's whole model) stood 0.36 m in front of the drawn pole, 9 m
##     tall, so Vesk stopped against nothing. f699: the post now stands on the pole, as thick as its foot plate.
##   - the glowing seam along the back edge ran straight through both poles. It stops at their foot plates now.
## The gap behind the pole stays too narrow for Vesk and open (stuck497 leaves the arena's gaps alone).
const D505 := preload("res://scripts/level/debris505/debris505.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f668") and preload("res://scripts/device.gd").tier() == "pc"
const SEAM := [[-20.0, -17.56], [-16.92, 16.96], [17.62, 20.0]]      # the seam's pieces, x from the arena's middle
const AT := Vector3(0.053, 0, -0.362)       # the drawn pole in the tower's own space (the light looks along +z); 0.26 m thick
const WIDE := 0.36                          # the solid post
static var _mesh: ArrayMesh

## A tower fresh from yard.gd: its solid post goes onto the pole, which gets a bolted foot. Both hang under the tower's node.
static func post(tower: Node3D) -> void:
	if not ON or tower == null: return
	for cs in tower.find_children("*", "CollisionShape3D", true, false):
		var b := (cs as CollisionShape3D).shape as BoxShape3D
		if b == null: continue
		var h := b.size.y
		b.size = Vector3(WIDE, h, WIDE)
		(cs as CollisionShape3D).position = AT + Vector3(0, h * 0.5, 0)
	var mi := MeshInstance3D.new(); mi.name = "F668Foot"; mi.mesh = _build(); mi.position = AT
	tower.add_child(mi)

static func _mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = metal; m.roughness = rough
	preload("res://scripts/level/metal507/metal507.gd").wear(m, 0.9)
	return m

static func _build() -> ArrayMesh:
	if _mesh: return _mesh
	var dark := _tool(); var bright := _tool()
	_box(dark, Vector3(0.44, 0.06, 0.44), Vector3(0, 0.03, 0), 0.014)            # plate
	for r in 4:                                                                 # stiffeners from the plate up the pole
		var x := Basis(Vector3.UP, r * PI / 2)
		D505._add_box(dark, Vector3(0.022, 0.2, 0.07), Transform3D(x, x * Vector3(0, 0.155, 0.145)), 0.005)
		D505._add_bolt(bright, x * Vector3(0.165, 0.06, 0.165), 0.022, 0.02, Vector3.UP)
	_mesh = ArrayMesh.new()
	for e in [[dark, _mat(Color(0.17, 0.175, 0.19), 0.45, 0.5)], [bright, _mat(Color(0.62, 0.64, 0.68), 0.85, 0.35)]]:
		(e[0] as SurfaceTool).commit(_mesh); _mesh.surface_set_material(_mesh.get_surface_count() - 1, e[1])
	return _mesh

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _box(st: SurfaceTool, sz: Vector3, at: Vector3, bev: float) -> void:
	D505._add_box(st, sz, Transform3D(Basis.IDENTITY, at), bev)
