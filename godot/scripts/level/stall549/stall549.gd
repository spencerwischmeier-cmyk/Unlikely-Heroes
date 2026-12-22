extends RefCounted
## stall549 (`--no-stall549` leaves it out; PC only): the plaza's market stalls, notice board and south gate up close. They
## were plain boxes: a solid counter and back wall, square posts, six slabs for a striped roof, a board on two sticks, bare
## gate piers and a disc with ten blocks for the brass gear. The stalls get a boarded counter, open shelves under the goods,
## posts on feet with braces, cloth that sags between the rafters and a scalloped edge; the board a framed face, a small
## roof and curling notes; the gate moulded piers, ribbed brackets and a cut gear. Each piece keeps its node, material, size
## and place, so the plaza merges them into the same draws; colliders, goods, signs and texts are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-stall549") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const C533 := preload("res://scripts/level/cele533/cele533.gd")
## what plaza.gd built, by box size
const BOXES := {
	counter = Vector3(3.0, 1.0, 0.9), top = Vector3(3.2, 0.08, 1.05), skirt = Vector3(3.0, 0.5, 0.04), shelf = Vector3(3.0, 2.0, 0.3), post = Vector3(0.1, 2.5, 0.1),
	roof = Vector3(0.56, 0.12, 2.4), valance = Vector3(0.53, 0.36, 0.04),
	leg = Vector3(0.14, 2.2, 0.14), board = Vector3(2.5, 1.4, 0.1), cap = Vector3(2.8, 0.14, 0.4), note = Vector3(0.66, 0.5, 0.01),
	plinth = Vector3(1.8, 0.7, 1.8), pier = Vector3(1.4, 4.0, 1.4), panel = Vector3(0.12, 3.6, 1.0), capital = Vector3(1.7, 0.3, 1.7), bracket = Vector3(2.4, 0.3, 0.5) }

static func dress(parts: Array) -> void:
	if not ON: return
	var kept := {}
	for mi: MeshInstance3D in parts:
		var key := ""
		if mi.mesh is BoxMesh:
			for k: String in BOXES: if (mi.mesh as BoxMesh).size.is_equal_approx(BOXES[k]): key = k; break
			if key == "roof" and absf(mi.position.x) > 1.3: key = "roof_l" if mi.position.x < 0.0 else "roof_r"      # the end strips hang over the side
			elif key == "post": key = "post_%s%s" % ["l" if mi.position.x < 0.0 else "r", "b" if mi.position.z < 0.0 else "f"]
		elif mi.mesh is SphereMesh and is_equal_approx((mi.mesh as SphereMesh).radius, 0.03): key = "pin"
		if key == "": continue
		if not kept.has(key): kept[key] = _shape(key)
		mi.mesh = kept[key]

## The gate's gear: the disc becomes the whole wheel, its ten blocks go. Lies along its own Y, like the disc.
static func gear(disc: MeshInstance3D, teeth: Array, hub: MeshInstance3D) -> void:
	if not ON: return
	var st := J535._tool()
	J535._put(st, C533.cog(0.72, 1.2, 0.2, 12)); J535._put(st, K511.tube(0.5, 0.5, 0.16))
	for i in 6:
		var d := Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6)); J535._rod(st, d * 0.4, d * 0.78, 0.07)
	disc.mesh = st.commit()
	for t: MeshInstance3D in teeth: t.queue_free()
	hub.mesh = K511._lathe([Vector2(0, 0.05), Vector2(0.1, 0.045), Vector2(0.14, 0.02), Vector2(0.15, 0.0), Vector2(0.36, 0.0), Vector2(0.38, 0.03), Vector2(0.43, 0.03), Vector2(0.45, 0.01), Vector2(0.45, -0.03), Vector2(0, -0.03)])

static func _shape(key: String) -> Mesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("stall549 " + key, func() -> Mesh: return _shape614(key))
static func _shape614(key: String) -> Mesh:
	var st := J535._tool()
	match key:
		"counter":      # boards between corner posts, on a set-back foot
			J535._box(st, Vector3(2.9, 0.1, 0.78), Vector3(0, -0.45, 0), 0.01); J535._box(st, Vector3(2.92, 0.9, 0.8), Vector3(0, 0.04, 0), 0.01)
			for s: float in [-1.0, 1.0]:
				for i in 15: J535._box(st, Vector3(0.184, 0.86, 0.03), Vector3((i - 7) * 0.19, 0.04, s * 0.412), 0.008)
				for i in 4: J535._box(st, Vector3(0.03, 0.86, 0.19), Vector3(s * 1.472, 0.04, (i - 1.5) * 0.196), 0.008)
				for z: float in [-0.41, 0.41]: J535._box(st, Vector3(0.09, 0.98, 0.09), Vector3(s * 1.46, 0, z), 0.014)
		"top":
			J535._box(st, Vector3(3.2, 0.055, 1.05), Vector3(0, 0.0125, 0), 0.02); J535._box(st, Vector3(3.1, 0.04, 0.96), Vector3(0, -0.03, 0), 0.01)
		"skirt": _grid(st, _swag, 72, 6, Vector3.BACK)
		"shelf":      # a back of boards with three shelves; the middle one carries the goods that hung in front of a wall
			for i in 15: J535._box(st, Vector3(0.196, 1.98, 0.03), Vector3((i - 7) * 0.2, 0, -0.13), 0.008)
			for s: float in [-1.0, 1.0]: J535._box(st, Vector3(0.06, 2.0, 0.3), Vector3(s * 1.47, 0, 0), 0.012)
			J535._box(st, Vector3(3.0, 0.04, 0.34), Vector3(0, 0.98, 0.0), 0.01)
			J535._box(st, Vector3(2.96, 0.035, 0.5), Vector3(0, 0.305, 0.12), 0.01); J535._box(st, Vector3(2.96, 0.06, 0.02), Vector3(0, 0.285, 0.36), 0.006)
			J535._box(st, Vector3(2.96, 0.035, 0.28), Vector3(0, -0.3, 0), 0.01)
			for x: float in [-0.98, 0.0, 0.98]: J535._rod(st, Vector3(x, 0.02, -0.11), Vector3(x, 0.29, 0.3), 0.016)
		"roof", "roof_l", "roof_r":
			_grid(st, _awning, 4, 26, Vector3.UP)
			if key != "roof": _grid(st, _side.bind(-1.0 if key == "roof_l" else 1.0), 26, 2, Vector3.LEFT if key == "roof_l" else Vector3.RIGHT)
		"valance": _grid(st, _edge, 16, 4, Vector3.BACK)
		"leg":
			J535._box(st, Vector3(0.13, 2.2, 0.13), Vector3.ZERO, 0.018); J535._box(st, Vector3(0.24, 0.1, 0.24), Vector3(0, -1.05, 0), 0.02)
		"board":
			J535._box(st, Vector3(2.4, 1.36, 0.03), Vector3.ZERO, 0.004)
			for i in 6: J535._box(st, Vector3(2.4, 0.226, 0.07), Vector3(0, (i - 2.5) * 0.23, 0), 0.008)
			for s: float in [-1.0, 1.0]:
				J535._box(st, Vector3(0.07, 1.4, 0.13), Vector3(s * 1.225, 0, 0), 0.014); J535._box(st, Vector3(2.5, 0.07, 0.1), Vector3(0, s * 0.68, 0), 0.014)
		"cap":      # a little pitched roof with a ridge and a board under the eaves
			for s: float in [-1.0, 1.0]:
				var one := J535._tool(); J535._box(one, Vector3(2.8, 0.025, 0.27), Vector3.ZERO, 0.008)
				for i in 14: J535._box(one, Vector3(0.018, 0.02, 0.26), Vector3((i - 6.5) * 0.2, 0.018, 0), 0.005)
				st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.RIGHT, s * 0.6), Vector3(0, 0.05, s * 0.11)))
			J535._rod(st, Vector3(-1.4, 0.135, 0), Vector3(1.4, 0.135, 0), 0.026); J535._box(st, Vector3(2.6, 0.08, 0.16), Vector3(0, -0.03, 0), 0.01)
		"note": _grid(st, _curl, 10, 8, Vector3.BACK)
		"pin": return K511._lathe([Vector2(0, 0.022), Vector2(0.018, 0.018), Vector2(0.028, 0.004), Vector2(0.03, -0.008), Vector2(0.022, -0.022), Vector2(0, -0.022)])
		"plinth":
			J535._box(st, Vector3(1.8, 0.34, 1.8), Vector3(0, -0.18, 0), 0.04); J535._box(st, Vector3(1.68, 0.3, 1.68), Vector3(0, 0.12, 0), 0.06); J535._box(st, Vector3(1.56, 0.1, 1.56), Vector3(0, 0.3, 0), 0.03)
		"pier":
			J535._box(st, Vector3(1.4, 4.0, 1.4), Vector3.ZERO, 0.07)
			for y: float in [-1.62, 1.5]: J535._box(st, Vector3(1.47, 0.1, 1.47), Vector3(0, y, 0), 0.035)
			for s: float in [-1.0, 1.0]: J535._box(st, Vector3(0.9, 2.7, 0.05), Vector3(0, -0.06, s * 0.7), 0.022)
		"panel":
			J535._box(st, Vector3(0.08, 3.6, 1.0), Vector3.ZERO, 0.02); J535._box(st, Vector3(0.12, 3.2, 0.62), Vector3.ZERO, 0.03)
			for z: float in [-0.44, 0.44]: J535._box(st, Vector3(0.12, 3.6, 0.1), Vector3(0, 0, z), 0.02)
			for y: float in [-1.74, 1.74]: J535._box(st, Vector3(0.12, 0.12, 1.0), Vector3(0, y, 0), 0.02)
		"capital":
			J535._box(st, Vector3(1.52, 0.1, 1.52), Vector3(0, -0.1, 0), 0.035); J535._box(st, Vector3(1.62, 0.08, 1.62), Vector3(0, -0.02, 0), 0.03); J535._box(st, Vector3(1.7, 0.13, 1.7), Vector3(0, 0.085, 0), 0.03)
		"bracket":      # an I-beam: two flanges, a web, stiffeners and rivets
			for s: float in [-1.0, 1.0]:
				J535._box(st, Vector3(2.4, 0.05, 0.5), Vector3(0, s * 0.125, 0), 0.012)
				for i in 9: J535._bolt(st, Vector3((i - 4) * 0.27, s * 0.15, 0.17), 0.024, 0.016, Vector3(0, s, 0)); J535._bolt(st, Vector3((i - 4) * 0.27, s * 0.15, -0.17), 0.024, 0.016, Vector3(0, s, 0))
			J535._box(st, Vector3(2.38, 0.24, 0.08), Vector3.ZERO, 0.01)
			for i in 5: J535._box(st, Vector3(0.04, 0.22, 0.42), Vector3((i - 2) * 0.55, 0, 0), 0.01)
		_:      # a stall post, "post_" + side + front/back; the front left one brings the roof's frame along
			var sx := -1.0 if key[5] == "l" else 1.0; var sz := -1.0 if key[6] == "b" else 1.0
			J535._box(st, Vector3(0.09, 2.44, 0.09), Vector3(0, -0.03, 0), 0.014); J535._box(st, Vector3(0.2, 0.03, 0.2), Vector3(0, -1.235, 0), 0.008); J535._box(st, Vector3(0.12, 0.16, 0.12), Vector3(0, -1.14, 0), 0.016)
			J535._rod(st, Vector3(0, 0.72, 0), Vector3(-sx * 0.42, 1.17, 0), 0.024); J535._rod(st, Vector3(0, 0.72, 0), Vector3(0, 1.17, -sz * 0.42), 0.024)
			if key == "post_lf":
				for x: float in [0.0, 0.97, 1.93, 2.9]: J535._box(st, Vector3(0.06, 0.06, 2.3), Vector3(x, 1.225, -0.9), 0.012)
				for z: float in [-1.98, -1.8, -0.9, 0.0, 0.2]: J535._rod(st, Vector3(-0.2, 1.268, z), Vector3(3.1, 1.268, z), 0.022)
	st.index()
	return st.commit()

## One sheet from `f`(u, v), u and v 0..1, seen from `out`; normals from the sheet's own slope.
static func _grid(st: SurfaceTool, f: Callable, nu: int, nv: int, out: Vector3) -> void:
	var one := J535._tool()
	var norm := func(u: float, v: float) -> Vector3:
		var a: Vector3 = f.call(minf(u + 0.01, 1.0), v) - f.call(maxf(u - 0.01, 0.0), v); var b: Vector3 = f.call(u, minf(v + 0.01, 1.0)) - f.call(u, maxf(v - 0.01, 0.0))
		var n := a.cross(b).normalized(); return n if n.dot(out) >= 0.0 else -n
	for i in nu:
		for j in nv:
			var q: Array = [Vector2(i, j), Vector2(i, j + 1), Vector2(i + 1, j + 1), Vector2(i + 1, j)]
			var p: Array = []; var n: Array = []
			for c: Vector2 in q: var uv := Vector2(c.x / nu, c.y / nv); p.append(f.call(uv.x, uv.y)); n.append(norm.call(uv.x, uv.y))
			var g: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]) + (p[2] - p[0]).cross(p[3] - p[0]); var flip: bool = g.dot(n[0] + n[2]) > 0.0
			for k: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
				var at: Vector3 = p[k]
				one.set_normal(n[k]); one.set_uv(Vector2(at.x + (at.z if absf(out.x) > 0.5 else 0.0), at.z if absf(out.y) > 0.5 else at.y)); one.add_vertex(at)
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

## A roof strip, back to front: taut over the frame's bars, a little slack between them, rolled over at the front.
static func _awning(u: float, v: float) -> Vector3:
	var z := -1.2 + v * 2.42; var y := 0.06
	for b: Vector2 in [Vector2(-1.08, -0.9), Vector2(-0.9, 0.0), Vector2(0.0, 0.9), Vector2(0.9, 1.1)]:
		if z > b.x and z < b.y: y -= 0.028 * (b.y - b.x) / 0.9 * sin((z - b.x) / (b.y - b.x) * PI)
	if z < -1.1: y -= (-1.1 - z) * 0.6
	if z > 1.1: y -= pow((z - 1.1) / 0.12, 2.0) * 0.06
	return Vector3((u - 0.5) * 0.562, y, z)

static func _side(u: float, v: float, s: float) -> Vector3:
	var p := _awning(0.5 + 0.5 * s, u)
	return p + Vector3(s * 0.015 * v, -v * (0.1 + 0.035 * absf(sin(u * PI * 9.0))), 0)

## The hanging edge under the front roll, two scallops a strip.
static func _edge(u: float, v: float) -> Vector3:
	return Vector3((u - 0.5) * 0.562, lerpf(0.19, -0.1 - 0.08 * absf(sin(u * TAU)), v), -0.01 + 0.014 * v * sin(u * TAU * 2.0))

## The cloth on the counter's front: gathered under the top, folds opening towards a scalloped hem.
static func _swag(u: float, v: float) -> Vector3:
	return Vector3((u - 0.5) * 2.94, lerpf(0.5, -0.19 - 0.06 * absf(sin(u * PI * 9.0)), v), 0.07 + (0.008 + 0.022 * v) * sin(u * TAU * 18.0))

## A pinned note whose lower corners have come away from the board (less than the text's own gap in front of it).
static func _curl(u: float, v: float) -> Vector3:
	var x := absf(u - 0.5) * 2.0; var lift := maxf(0.0, x + (1.0 - v) - 1.45)
	return Vector3((u - 0.5) * 0.66, (v - 0.5) * 0.5 + lift * 0.03, 0.004 + lift * lift * 0.022)
