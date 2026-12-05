extends RefCounted
## Phone memory and draw pass (phone29, 2026-12-04), phones only. The fall-QA railings (x_geo23.gd, x_geo26.gd,
## x_geo_edges28.gd) are built from many small pieces: every post, top bar, glow line and rope segment is its
## own MeshInstance3D (edges28's junkyard rope rails alone are ~600 nodes, +3 MB at level build on the
## phone, and every piece then goes through the static batcher's planning while the intro plays, which is
## when the phone's wasm heap peaks). Here the plain pieces under each railing root are merged straight away
## into one mesh per material (and shadow setting) per 32 m cell per root, so the level never holds the pieces and the
## batcher has a handful of meshes instead of hundreds. Same look; colliders and anything with a script or
## children (boom bars, gates) are left alone. Named x_p so it runs after the x_geo passes.
## `--no-rail-merge` (or the master `--no-phone29`) leaves the pieces as they are; `--rail-merge-log` prints counts.

const Device := preload("res://scripts/device.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const M := preload("res://scripts/mats.gd")
const ROOTS := ["Geo23Mast", "Geo26Mast", "Geo26Plaza", "Geo26Guards", "Geo26TerraceGuards", "Geo26Rails_", "Edges28Gallery", "Edges28Rope_"]
const MAX_VERTS := 32768
const CELL := 32.0
const VIS_END := 70.0

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return Device.phone() and not a.has("--no-phone29") and not a.has("--no-rail-merge")

static func build(L) -> void:
	if not on(): return
	var log_on := OS.get_cmdline_user_args().has("--rail-merge-log")
	var n_in := 0; var n_out := 0
	for c in L.get_children():
		if not (c is Node3D) or c.get_script() != null: continue
		var nm := String(c.name)
		var hit := false
		for r: String in ROOTS:
			if nm == r or (r.ends_with("_") and nm.begins_with(r)): hit = true; break
		if not hit: continue
		var remap := {}
		# the junkyard's rope rails: y_junk_retrofit.gd would give every rope and post piece its own object-space
		# kitbash shader (one draw each, never batched: ~70 more draws on the Scrap Heap). Merged here first
		# (the retrofit only takes primitive meshes), with a world-mapped fibre texture on the ropes instead.
		if nm.begins_with("Edges28Rope_"): remap[JK.mat("rope")] = rope_mat()
		var res := merge_children(c, remap)
		n_in += res[0]; n_out += res[1]
	if log_on: print("[phone29] railing pieces merged: %d -> %d meshes" % [n_in, n_out])

static var _rope: StandardMaterial3D
## the merged ropes: cloth weave mapped in world space (a merged mesh has no per-piece object space), darker
## like the retrofit's grimy rope
static func rope_mat() -> StandardMaterial3D:
	if _rope == null:
		_rope = M.surface("cloth", Color(0.34, 0.26, 0.19), 0.0, 0.95, 2.5, true)
	return _rope

## merges the plain MeshInstance3D children of `root` (no script, no children, one triangle surface) per
## material and shadow setting; returns [pieces merged, meshes made]
static func merge_children(root: Node3D, remap := {}) -> Array:
	var groups := {}           # key -> [material, cast_shadow, [MeshInstance3D...]]
	for c in root.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_script() != null or mi.get_child_count() > 0 or not mi.visible: continue
		if mi.mesh == null or mi.mesh.get_surface_count() != 1: continue
		if not (mi.mesh is PrimitiveMesh) and (mi.mesh as ArrayMesh) == null: continue
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES: continue
		if mi.get_surface_override_material(0) != null: continue
		var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
		if mat == null: continue
		mat = remap.get(mat, mat)
		# per 32 m cell too: a root's pieces can be spread over several islands, and one mesh across them
		# would never be culled
		var o := mi.transform.origin
		var key := "%d_%d_%d_%d" % [mat.get_instance_id(), mi.cast_shadow, floori(o.x / CELL), floori(o.z / CELL)]
		if not groups.has(key): groups[key] = [mat, mi.cast_shadow, []]
		groups[key][2].append(mi)
	var cache := {}            # mesh instance id -> arrays (the shared post/rope/box meshes are read once)
	var n_in := 0; var n_out := 0
	for key in groups:
		var g: Array = groups[key]
		var list: Array = g[2]
		if list.size() < 2: continue
		var pos := PackedVector3Array(); var nor := PackedVector3Array(); var tan := PackedFloat32Array()
		var uv := PackedVector2Array(); var idx := PackedInt32Array()
		var has_tan := true; var has_uv := true
		for mi: MeshInstance3D in list:
			var mid := mi.mesh.get_instance_id()
			if not cache.has(mid): cache[mid] = mi.mesh.surface_get_arrays(0)
			var a: Array = cache[mid]
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if pos.size() + v.size() > MAX_VERTS:
				n_out += _flush(root, g, pos, nor, tan, uv, idx)
				has_tan = true; has_uv = true
				pos = PackedVector3Array(); nor = PackedVector3Array(); tan = PackedFloat32Array(); uv = PackedVector2Array(); idx = PackedInt32Array()
			var xf := mi.transform
			var nb := xf.basis.inverse().transposed()
			var base := pos.size()
			var vn: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var vt: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
			var vu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			if vt.size() != v.size() * 4: has_tan = false
			if vu.size() != v.size(): has_uv = false
			for i in v.size():
				pos.append(xf * v[i])
				nor.append((nb * vn[i]).normalized() if i < vn.size() else Vector3.UP)
				if has_tan:
					var t := (xf.basis * Vector3(vt[i * 4], vt[i * 4 + 1], vt[i * 4 + 2])).normalized()
					tan.append_array([t.x, t.y, t.z, vt[i * 4 + 3]])
				if has_uv: uv.append(vu[i])
			var ix = a[Mesh.ARRAY_INDEX]
			if ix == null:
				for i in v.size(): idx.append(base + i)
			else:
				for i in (ix as PackedInt32Array): idx.append(base + i)
			root.remove_child(mi); mi.free()
			n_in += 1
		n_out += _flush(root, g, pos, nor, tan, uv, idx)
	return [n_in, n_out]

static func _flush(root: Node3D, g: Array, pos: PackedVector3Array, nor: PackedVector3Array, tan: PackedFloat32Array,
		uv: PackedVector2Array, idx: PackedInt32Array) -> int:
	if pos.is_empty(): return 0
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_INDEX] = idx
	if tan.size() == pos.size() * 4: arr[Mesh.ARRAY_TANGENT] = tan
	if uv.size() == pos.size(): arr[Mesh.ARRAY_TEX_UV] = uv
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var out := MeshInstance3D.new(); out.name = "Merged"; out.mesh = am; out.material_override = g[0]
	out.cast_shadow = g[1]
	# the pieces were small, so phones stopped drawing them at 28-42 m (systems/phone_trim.gd); a merged
	# cell is big, so it gets the 70 m of a mid-sized piece rather than drawing as far as a building
	out.visibility_range_end = VIS_END
	root.add_child(out)
	return 1
