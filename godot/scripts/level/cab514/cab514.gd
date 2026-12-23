extends RefCounted
## cab514 (`--no-cab514` = off; PC only, nothing built on phones or the web): the windows of the tram cars and the cable gondolas. They were
## plain pale blue plates on a solid body. Each gets front502's glass 8 mm in front of it with a cabin behind it: benches, a grab pole
## and the windows of the far side. The shape of the plate, its rounded edge and the car itself are untouched.
##   mesh()  chaos.gd mesh_of(): the merged tram car gets one more surface, so every placed car has it
##   node()  chaos.gd model() and route_life.gd: a gondola made of separate pieces gets one small mesh for all its windows
const F := preload("res://scripts/level/front502/front503.gd")
const G1076 := preload("res://scripts/level/g1076/g1076.gd")
const PANE := "cx_glass"
const KIND := 0.33                    # front502.gdshader: a cabin
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cab514")
static var _mat: ShaderMaterial

static func _on() -> bool: return ON and F.Device.tier() == "pc" and not F.Device.lite()

static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = preload("res://scripts/level/front502/front502.gdshader")
	return _mat

static func _add(out: Array, tris: PackedVector3Array) -> void:
	var bb := F._box(tris); var s := bb.size
	var n := Vector3(0, 0, 1) if s.z < s.x else Vector3(1, 0, 0)
	F._face(out, tris, bb, n, KIND, F.BOOST, 0.0)
	F._face(out, tris, bb, -n, KIND, F.BOOST, 0.0)            # (the side in the body is never seen)

static func mesh(am: ArrayMesh) -> void:
	if not _on(): return
	for i in am.get_surface_count():
		var m := am.surface_get_material(i)
		if m == null or m.resource_name != PANE: continue
		var out: Array = F._new()
		for pane: PackedVector3Array in F._pieces(F._tris(am.surface_get_arrays(i))): _add(out, pane)
		F._commit(am, out, _material())
		if G1076.ON: am.surface_set_material(i, G1076.rubber(m))
		return

static func node(root: Node3D) -> void:
	preload("res://scripts/level/gond527/gond527.gd").node(root)   # gond527: the body round the windows
	if root == null or not _on(): return
	var out: Array = F._new()
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var m := mi.get_active_material(0) if mi.mesh else null
		if m == null or m.resource_name != PANE: continue
		var xf := mi.transform; var p := mi.get_parent()
		while p != root and p is Node3D: xf = (p as Node3D).transform * xf; p = p.get_parent()
		_add(out, xf * F._tris(mi.mesh.surface_get_arrays(0)))
		if G1076.ON: mi.material_override = G1076.rubber(m)
	var am := ArrayMesh.new()
	F._commit(am, out, _material())
	if am.get_surface_count() == 0: return
	var f := MeshInstance3D.new(); f.name = "Cab514"; f.mesh = am
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(f)
