extends RefCounted
## g1114: Vesk's right hand closed round the wrench. The suit's hand is one stiff piece on one bone, its fingers half open. While the wrench
## is out he wears a copy of his skin in which the three fingers are bent at their joints round the handle and the thumb lies against it.
## The bent points were worked out once by fist_bake.gd and lie in fist.res; if the model ever changes, its point count no longer fits, the
## hand stays as it was, and fist_bake.gd has to be run again.
const GRIP := Vector3(-0.0426, 0.2020, -0.0573)      # the middle of the handle in the hand bone's frame, metres: y runs to the fingertips, -z out of the palm
const DIR := Vector3(-0.7870, 0.4113, 0.4599)       # where the jaws point: out past the thumb
const FILE := "res://scripts/level/g1086/fist.res"
static var _open: ArrayMesh
static var _shut: ArrayMesh

static func build(p: Node3D) -> void:
	var mi := skin(p)
	if mi == null: return
	var m := mi.mesh as ArrayMesh
	if m != _open or _shut == null:
		_open = m; _shut = bent(m)
	if _shut != null: p.set_meta("g1086_hand", mi)

static func close(p: Node3D, on: bool) -> void:
	if not p.has_meta("g1086_hand"): return
	var mi: MeshInstance3D = p.get_meta("g1086_hand")
	var want := _shut if on else _open
	if mi.mesh != want and (mi.mesh == _open or mi.mesh == _shut): mi.mesh = want

## the skinned mesh that carries the right hand
static func skin(p: Node3D) -> MeshInstance3D:
	var sk: Skeleton3D = p.skel; var hand := sk.get_bone_parent(p.gun_bone)
	for mi: MeshInstance3D in p.body.find_children("*", "MeshInstance3D", true, false):
		if mi.skin != null and mi.mesh is ArrayMesh and mi.mesh.get_surface_count() == 1 and bind(mi, sk, hand) >= 0: return mi
	return null

static func bind(mi: MeshInstance3D, sk: Skeleton3D, bone: int) -> int:
	for i in mi.skin.get_bind_count():
		if mi.skin.get_bind_bone(i) == bone or mi.skin.get_bind_name(i) == sk.get_bone_name(bone): return i
	return -1

static func bent(m: ArrayMesh) -> ArrayMesh:
	var f := load(FILE) as Resource
	var n := m.surface_get_array_len(0)
	if f == null or int(f.get_meta("points")) != n: return null
	var fmt := m.surface_get_format(0)
	if fmt & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES: return null
	var ix: PackedInt32Array = f.get_meta("ix"); var pos: PackedVector3Array = f.get_meta("pos"); var nrm: PackedVector3Array = f.get_meta("nrm")
	var s := RenderingServer.mesh_get_surface(m.get_rid(), 0)
	if s.is_empty(): return null
	var v: PackedByteArray = s.vertex_data
	var n_at := RenderingServer.mesh_surface_get_format_offset(fmt, n, Mesh.ARRAY_NORMAL); var step := RenderingServer.mesh_surface_get_format_normal_tangent_stride(fmt, n)
	for i in ix.size():
		var a := ix[i] * 12
		v.encode_float(a, pos[i].x); v.encode_float(a + 4, pos[i].y); v.encode_float(a + 8, pos[i].z)
		var o := nrm[i].octahedron_encode(); a = n_at + ix[i] * step
		v.encode_u16(a, clampi(int(o.x * 65535.0), 0, 65535)); v.encode_u16(a + 2, clampi(int(o.y * 65535.0), 0, 65535))
	var r := m.duplicate() as ArrayMesh
	r.surface_update_vertex_region(0, 0, v)
	return r
