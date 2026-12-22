extends RefCounted
## leaf611 (`--no-leaf611` = leaf603 as it was; PC only): leaf603's leaf balls at a fifth of the cost. The market and the
## plaza draw them as groups up to 164 m wide, and Godot picks one version for a whole group, so all of a group was drawn
## in full while Vesk stood anywhere in it. The groups are now 16 m squares (same balls, same places), each ball has two
## versions in between (no undersides from about 9 m, flat outer leaves from about 17 m), and the reactive bush, joined out
## of three balls, keeps the balls' simpler versions instead of losing them.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-leaf611") and preload("res://scripts/device.gd").tier() == "pc"
const CELL := 16.0
const MID := 0.011      # from about 9 m
const FLAT := 0.021     # from about 17 m: flat outer leaves
const FAR := 0.034      # from about 27 m: no inner leaves

## Added to a kit's batch key: which square a leaf ball stands in; nothing for any other mesh.
static func square(mesh: Mesh, at: Vector3) -> String:
	if not ON or not mesh.has_meta("leaf611"): return ""
	return "_%d_%d" % [floori(at.x / CELL), floori(at.z / CELL)]

## The versions of a ball, in corner numbers. The first `body` are its core, `lit` is where each outer leaf starts and
## `inner` where each shaded one does (two triangles, kept until FAR: without them the ball turned darker and thinner where
## it switched), `far` is leaf603's own simplest version.
static func lods(m: ArrayMesh, body: int, lit: PackedInt32Array, inner: PackedInt32Array, far: PackedInt32Array) -> Dictionary:
	m.set_meta("leaf611", true)
	var under := PackedInt32Array()
	for a in inner:
		for k in 6: under.append(a + k)
	var mid := PackedInt32Array(range(body)) + under
	for a in lit:      # a leaf's six triangles are [middle, next corner, corner]; the first three are its left half
		var c := func(k: int) -> int: return a + k * 3 + 2
		mid.append_array([a, c.call(2), c.call(0), a, c.call(3), c.call(2), a + 9, c.call(4), c.call(3), a + 9, c.call(0), c.call(4)])
	return {MID: mid, FLAT: far + under, FAR: far}

## `parts` ([ball, place] each) as one surface of `to`, with the balls' simpler versions.
static func join(to: ArrayMesh, parts: Array, mat: Material) -> void:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var col := PackedColorArray(); var ids := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for p: Array in parts:
		var a := (p[0] as ArrayMesh).surface_get_arrays(0); var xf: Transform3D = p[1]; var turn := xf.basis.inverse().transposed(); var base := v.size()
		v.append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); col.append_array(a[Mesh.ARRAY_COLOR])
		for q: Vector3 in a[Mesh.ARRAY_NORMAL]: n.append((turn * q).normalized())
		var own: Dictionary = p[0].get_meta("lods611"); var all := [a[Mesh.ARRAY_INDEX], own[MID], own[FLAT], own[FAR]]
		for k in 4:
			for i: int in all[k]: ids[k].append(i + base)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ids[0]
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {MID: ids[1], FLAT: ids[2], FAR: ids[3]}); to.surface_set_material(to.get_surface_count() - 1, mat)
