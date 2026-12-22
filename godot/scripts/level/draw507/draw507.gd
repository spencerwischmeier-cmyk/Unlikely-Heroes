extends RefCounted
## draw507: loose pieces of the same shape share one mesh. PC tier only (called by pop222 on its walk over the level).
## `--no-draw507` turns it off, `--draw507-log` prints what it did, `--draw507-check` prints any mesh that a script
## resizes afterwards (none did in a full story run).
##
## Forward+ draws neighbours in its sorted list in one instanced call when they have the same mesh and material, but most
## of the level's boxes and cylinders are made one by one, each with a mesh resource of its own, so equal ones never met.
## Here a piece whose primitive mesh has the same class, sizes and material as an earlier one's takes that one. Pieces of
## scripted owners aren't visited (pop222's rule), and nothing else about a piece changes.
static var ON := not OS.get_cmdline_user_args().has("--no-draw507")
static var CHECK := OS.get_cmdline_user_args().has("--draw507-check")
static var _by := {}                 # what a mesh is -> the shared one
static var _known := {}              # mesh -> the shared one
static var _watched: Array = []
static var n := 0
static var n_meshes := 0

static func share(g: MeshInstance3D) -> void:
	var m := g.mesh
	if not (m is PrimitiveMesh) or m.resource_path != "": return
	var to: Mesh = _known.get(m)
	if to == null:
		var k := _key(m as PrimitiveMesh)
		if k.is_empty(): return
		to = _by.get(k)
		if to == null: to = m; _by[k] = m
		else: n_meshes += 1
		_known[m] = to
		if CHECK: _watched.append([m, k, String(g.get_path())])
	if to != m: g.mesh = to; n += 1

static func done(L: Node) -> void:
	if CHECK:
		var w := Watch.new(); w.name = "Draw507Check"; w.list = _watched; _watched = []
		L.add_child(w)
	if OS.get_cmdline_user_args().has("--draw507-log"): print("[draw507] %d pieces took another's mesh; %d equal meshes dropped, %d kept" % [n, n_meshes, _by.size()])
	_by.clear(); _known.clear(); n = 0; n_meshes = 0

## everything that makes the mesh what it is; empty: leave it alone
static func _key(m: PrimitiveMesh) -> Array:
	if m.get_script() != null or m.custom_aabb != AABB(): return []
	var k := [m.get_class(), m.material.get_instance_id() if m.material else 0, m.flip_faces, m.add_uv2, m.uv2_padding, m.lightmap_size_hint]
	match m.get_class():
		"BoxMesh": k.append_array([m.size, m.subdivide_width, m.subdivide_height, m.subdivide_depth])
		"CylinderMesh": k.append_array([m.top_radius, m.bottom_radius, m.height, m.radial_segments, m.rings, m.cap_top, m.cap_bottom])
		"SphereMesh": k.append_array([m.radius, m.height, m.radial_segments, m.rings, m.is_hemisphere])
		"CapsuleMesh": k.append_array([m.radius, m.height, m.radial_segments, m.rings])
		"TorusMesh": k.append_array([m.inner_radius, m.outer_radius, m.rings, m.ring_segments])
		"PrismMesh": k.append_array([m.left_to_right, m.size, m.subdivide_width, m.subdivide_height, m.subdivide_depth])
		"PlaneMesh", "QuadMesh": k.append_array([m.size, m.subdivide_width, m.subdivide_depth, m.center_offset, m.orientation])
		_: return []
	return k

## --draw507-check: every mesh, shared or given up, still what it was when it was looked at? 60 a frame
class Watch extends Node:
	var list: Array = []
	var i := 0
	func _process(_dt: float) -> void:
		for q in mini(60, list.size()):
			i = (i + 1) % list.size()
			var e: Array = list[i]
			var k: Array = load("res://scripts/level/draw507/draw507.gd")._key(e[0])
			if k != e[1]: print("[draw507] RESIZED after sharing: %s -> %s, seen at %s" % [e[1], k, e[2]]); e[1] = k
