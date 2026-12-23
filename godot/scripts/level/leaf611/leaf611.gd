extends RefCounted
## leaf611 (`--no-leaf611` = leaf603's groups as they were; PC only): the market and the plaza draw leaf603's leaf balls as
## groups up to 164 m wide, and Godot picks one version for a whole group, so all of a group was drawn in full while Vesk
## stood anywhere in it. The groups are now 16 m squares (same balls, same places). And the reactive bush, joined out of three
## balls, keeps the balls' lighter versions (g642's steps, or leaf603's one with --no-g642) instead of losing them.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-leaf611") and preload("res://scripts/device.gd").tier() == "pc"
const CELL := 16.0

## Added to a kit's batch key: which square a leaf ball stands in; nothing for any other mesh.
static func square(mesh: Mesh, at: Vector3) -> String:
	if not ON or not mesh.has_meta("leaf611"): return ""
	return "_%d_%d" % [floori(at.x / CELL), floori(at.z / CELL)]

## `m` is a leaf ball: its groups are split, and join() can carry its lighter versions over.
static func ball(m: ArrayMesh, lods: Dictionary) -> void:
	if ON: m.set_meta("leaf611", lods)

## `parts` ([ball, place] each) as one surface of `to`, with the balls' lighter versions. `sized`: the size a version is good for shrinks
## with the balls (o834's window boxes, 26 cm across).
static func join(to: ArrayMesh, parts: Array, mat: Material, sized := false) -> void:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var col := PackedColorArray(); var full := PackedInt32Array(); var lods := {}
	for p: Array in parts:
		var a := (p[0] as ArrayMesh).surface_get_arrays(0); var xf: Transform3D = p[1]; var turn := xf.basis.inverse().transposed(); var base := v.size()
		v.append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); col.append_array(a[Mesh.ARRAY_COLOR])
		for q: Vector3 in a[Mesh.ARRAY_NORMAL]: n.append((turn * q).normalized())
		for i: int in a[Mesh.ARRAY_INDEX]: full.append(i + base)
		var own: Dictionary = p[0].get_meta("leaf611")
		for e: float in own:
			var at := snappedf(e * xf.basis.x.length(), 0.00001) if sized else e
			var ix: PackedInt32Array = lods.get(at, PackedInt32Array())
			for i: int in own[e]: ix.append(i + base)
			lods[at] = ix
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = full
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods); to.surface_set_material(to.get_surface_count() - 1, mat)
