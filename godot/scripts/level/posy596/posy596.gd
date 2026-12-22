extends RefCounted
## posy596 (`--no-posy596` leaves it out; PC only): the greenery at the cable stations, on the viaduct and on the balloon
## barge up close: the garden lamp with its hanging basket (rt_garden_lamp), the flower boxes (rt_flowers_a/b) and the
## planter (kit/planter). Leaves were smooth green balls, the trailing vines rows of balls hanging in the air, flowers
## beads, posts six-sided. Each surface keeps its place, size, colour, material and order; only the shapes are new.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-posy596") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const F686 := preload("res://scripts/level/frond686/frond686.gd")      # curved leaves (--no-frond686)
const SURFACES := {"rt_garden_lamp": 14, "rt_flowers_a": 8, "rt_flowers_b": 8, "kit/planter": 8}
static var _made := {}      # model -> new mesh

static func shape(path: String, old: Mesh) -> Mesh:
	if not ON or old == null: return old
	for key: String in SURFACES:
		if not path.contains(key): continue
		if old.get_surface_count() != SURFACES[key]: return old
		if not _made.has(key):
			var s := Parts.new(SURFACES[key], hash(key))
			match key:
				"rt_garden_lamp": _lamp(s)
				"kit/planter": _planter(s)
				_: _flowerbox(s, key.ends_with("a"))
			_made[key] = s.mesh(old)
			preload("res://scripts/level/g638/g638.gd").petals(key, _made[key])      # matte petals
			_shadows(old, _made[key])
		return _made[key]
	return old

## draw506 keeps each kit mesh's corners to draw all its shadows in one go: the new mesh takes the old one's place there.
static func _shadows(old: Mesh, new: Mesh) -> void:
	var path := "res://scripts/level/draw506/draw506.gd"
	if not ResourceLoader.exists(path): return
	var D = load(path)
	if not D._kept.has(old): return
	D._kept.erase(old); D._kept[new] = []
	for s in new.get_surface_count(): D.keep_more(new, new.surface_get_arrays(s), new.surface_get_material(s))

static func fit(n: Node, path: String) -> void:
	if not ON or n == null: return
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mi.mesh = shape(path, mi.mesh)

## One mesh in the making: per surface the solid parts, and the leaves and petals (loose corners, joined at the end).
class Parts:
	var solid := []; var loose := []; var leaves := []; var rng := RandomNumberGenerator.new()
	func _init(count: int, seed_: int) -> void:
		rng.seed = seed_
		for i in count: solid.append(J535._tool()); loose.append(J535._tool()); leaves.append(F686.Leaves.new())
	func mesh(old: Mesh) -> Mesh:
		if F686.ON: return F686.mesh(solid, leaves, old)
		var out := ArrayMesh.new()
		for i in solid.size():
			var add: SurfaceTool = loose[i]; add.index(); var part := add.commit()
			if part.get_surface_count() > 0: (solid[i] as SurfaceTool).append_from(part, 0, Transform3D.IDENTITY)
			var n := out.get_surface_count(); (solid[i] as SurfaceTool).generate_tangents(); (solid[i] as SurfaceTool).commit(out)
			if out.get_surface_count() == n: out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, old.surface_get_arrays(i))
			out.surface_set_material(i, old.surface_get_material(i))
		return out
	## A round stem through `pts` with a radius at each, `sides` flat sides, smooth to the light.
	func stem(s: int, pts: Array, rad: Array, sides: int) -> void:
		var one := J535._tool(); var rings := []; var x := Vector3.ZERO
		for i in pts.size():
			var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			x = (x - d * x.dot(d)) if i > 0 else d.cross(Vector3.FORWARD if absf(d.z) < 0.8 else Vector3.RIGHT)
			x = x.normalized(); var z := x.cross(d); var ring := []
			for k in sides: ring.append(x * cos(TAU * k / sides) + z * sin(TAU * k / sides))
			rings.append(ring)
		for i in pts.size() - 1:
			for k in sides:
				for v in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
					var o: Vector3 = rings[i + v[0]][(k + v[1]) % sides]
					one.set_normal(o); one.set_uv(Vector2(float(k + v[1]) / sides, i + v[0])); one.add_vertex(pts[i + v[0]] + o * float(rad[i + v[0]]))
		one.index(); (solid[s] as SurfaceTool).append_from(one.commit(), 0, Transform3D.IDENTITY)
	## A leaf or petal folded along its middle, seen from both sides.
	func blade(s: int, root: Vector3, dir: Vector3, up: Vector3, ln: float, half: float, droop := 0.2, petal := false) -> void:
		if F686.ON: F686.blade(leaves[s], root, dir, up, ln, half, droop, petal); return
		var side := dir.cross(up).normalized(); var n := side.cross(dir).normalized()
		var mid := root + dir * ln * 0.45 + n * ln * 0.06; var tip := root + dir * ln - n * ln * droop
		for k: float in [1.0, -1.0]:
			var edge := mid + side * half * k + n * ln * 0.08
			_two(s, root, edge, mid, n - side * k * 0.35, Vector2(0.5, 0), Vector2(0.5 + 0.5 * k, 0.45), Vector2(0.5, 0.45))
			_two(s, mid, edge, tip, n - side * k * 0.35, Vector2(0.5, 0.45), Vector2(0.5 + 0.5 * k, 0.45), Vector2(0.5, 1))
	func _two(s: int, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
		var st: SurfaceTool = loose[s]; n = n.normalized()
		for v in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [b, ub]]: st.set_normal(n); st.set_uv(v[1]); st.add_vertex(v[0])
	## A mound of leaves: a dark heart `r` wide with leaves in `dark` and `light` standing out to the old ball's edge.
	func clump(dark: int, light: int, at: Vector3, r: Vector3, count: int, ln: float) -> void:
		var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 12; ball.rings = 6
		(solid[dark] as SurfaceTool).append_from(ball, 0, Transform3D(Basis.from_scale(r * 1.5), at))
		for i in count:
			var y := 1.0 - 1.75 * (i + 0.5) / count; var q := sqrt(maxf(0.0, 1.0 - y * y)); var a := i * 2.39996 + rng.randf_range(-0.25, 0.25)
			var o := Vector3(q * cos(a), y, q * sin(a)); var root := at + o * r * 0.7
			var dir := (o * 0.8 + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.5), rng.randf_range(-0.6, 0.6))).normalized()
			var up := (o + Vector3(0, 0.6, 0)).normalized()
			if absf(dir.dot(up)) > 0.95: up = Vector3(up.z, up.x, up.y)
			blade(light if i % 3 != 0 else dark, root, dir, up, ln * rng.randf_range(0.8, 1.2), ln * 0.36)
	## Crumbled soil: flat lumps of all sizes turned every way round.
	func crumbs(s: int, at: Vector3, half: Vector2, count: int, size: float) -> void:
		for i in count:
			var q := size * rng.randf_range(0.35, 1.0); var one := J535._tool(); J535._box(one, Vector3(q, q * 0.35, q * rng.randf_range(0.6, 1.0)), Vector3.ZERO, q * 0.12)
			(solid[s] as SurfaceTool).append_from(one.commit(), 0, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))), at + Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(-0.01, 0.01), rng.randf_range(-half.y, half.y))))
	## A stem hanging from `at` with leaves in pairs down it.
	func vine(dark: int, light: int, at: Vector3, out: Vector3, length: float, ln: float) -> void:
		var pts := [at]; var n := maxi(3, int(length / 0.095)); var side := Vector3(-out.z, 0, out.x)
		for i in range(1, n + 1): pts.append(at + out * 0.05 * minf(1.0, i * 0.7) + side * sin(i * 1.3 + at.x * 9.0) * 0.012 + Vector3(0, -length * i / n, 0))
		var rad := []; for i in pts.size(): rad.append(lerpf(0.006, 0.002, float(i) / n))
		stem(dark, pts, rad, 3)
		for i in range(1, pts.size()):
			for k: float in [1.0, -1.0]:
				var dir := (side * k * 0.8 + out * 0.45 + Vector3(0, -0.7, 0)).normalized().rotated(Vector3.UP, rng.randf_range(-0.4, 0.4))
				blade(light if (i + int(k > 0.0)) % 3 != 0 else dark, pts[i], dir, (out + Vector3(0, 0.6, 0)).normalized(), ln * lerpf(1.0, 0.6, float(i) / n) * rng.randf_range(0.85, 1.15), ln * 0.3)
		blade(light, pts[-1], (Vector3.DOWN + out * 0.2).normalized(), out, ln * 0.6, ln * 0.18)
	## A five-petal flower `r` wide in surface `s` on a little stalk, its middle in `heart`.
	func flower(s: int, heart: int, stalk: int, at: Vector3, r: float, up: Vector3) -> void:
		up = up.normalized(); var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized().rotated(up, rng.randf() * TAU); var z := x.cross(up)
		for k in 5:
			var a := TAU * k / 5.0; blade(s, at, (x * cos(a) + z * sin(a) + up * 0.45).normalized(), up, r, r * 0.42, 0.12, true)
		var ball := SphereMesh.new(); ball.radius = r * 0.24; ball.height = r * 0.36; ball.radial_segments = 7; ball.rings = 3
		J535._put(solid[heart], ball, at + up * r * 0.12)
		stem(stalk, [at - up * r * 1.5, at], [r * 0.06, r * 0.05], 3)

static func _lathe(line: Array) -> ArrayMesh:
	var typed: Array[Vector2] = []; typed.assign(line); return K511._lathe(typed)

# ---- the lamp: post at the origin, lantern at x 0.56, basket at x -0.5
static func _lamp(s: Parts) -> void:
	J535._box(s.solid[0], Vector3(0.42, 0.13, 0.42), Vector3(0, 0.065, 0), 0.018); J535._box(s.solid[0], Vector3(0.35, 0.07, 0.35), Vector3(0, 0.155, 0), 0.022); J535._box(s.solid[0], Vector3(0.27, 0.06, 0.27), Vector3(0, 0.21, 0), 0.018)
	var post: SurfaceTool = s.solid[1]
	J535._put(post, _lathe([Vector2(0, 0.56), Vector2(0.066, 0.56), Vector2(0.07, 0.5), Vector2(0.088, 0.44), Vector2(0.09, 0.34), Vector2(0.076, 0.31), Vector2(0.078, 0.29), Vector2(0.09, 0.27), Vector2(0.09, 0.235), Vector2(0, 0.235)]))
	J535._put(post, _lathe([Vector2(0, 3.32), Vector2(0.036, 3.32), Vector2(0.042, 3.2), Vector2(0.046, 2.6), Vector2(0.056, 1.6), Vector2(0.062, 0.55), Vector2(0, 0.55)]))
	for i in 8:      # raised ribs up the lower post
		var a := TAU * i / 8.0; var o := Vector3(cos(a), 0, sin(a)); J535._rod(post, o * 0.057 + Vector3(0, 0.58, 0), o * 0.051 + Vector3(0, 1.6, 0), 0.009)
	var arch := [Vector3(0, 3.28, 0)]
	for i in 17: arch.append(Vector3(0.28 - 0.28 * cos(PI * i / 16.0), 3.44 + 0.285 * sin(PI * i / 16.0), 0))
	arch.append(Vector3(0.56, 3.27, 0)); var rad := []; for i in arch.size(): rad.append(lerpf(0.036, 0.022, float(i) / arch.size()))
	s.stem(1, arch, rad, 14)
	var brass: SurfaceTool = s.solid[2]
	var ring := [Vector2(0.03, 0.03), Vector2(0.075, 0.03), Vector2(0.088, 0.018), Vector2(0.1, 0.012), Vector2(0.105, 0.0), Vector2(0.1, -0.012), Vector2(0.088, -0.018), Vector2(0.075, -0.03), Vector2(0.03, -0.03)]
	for y: float in [0.5, 1.62, 3.3]:
		var k := 1.0 if y < 1.0 else (0.86 if y < 2.0 else 0.6); J535._put(brass, _lathe(ring.map(func(p: Vector2) -> Vector2: return Vector2(p.x * k, p.y))), Vector3(0, y, 0))
	# a scroll inside the arch, and the lantern's cap
	var curl := []; for i in 13: var a := -0.5 + i * 0.42; var r := 0.105 - i * 0.0068; curl.append(Vector3(0.135 + cos(a) * r * -1.0, 3.42 + sin(a) * r, 0))
	var thin := []; for i in curl.size(): thin.append(0.008)
	s.stem(2, curl, thin, 6)
	J535._put(brass, _lathe([Vector2(0, 0.31), Vector2(0.018, 0.305), Vector2(0.026, 0.285), Vector2(0.018, 0.265), Vector2(0.035, 0.25), Vector2(0.075, 0.23), Vector2(0.125, 0.19), Vector2(0.133, 0.175), Vector2(0.133, 0.155), Vector2(0.12, 0.148), Vector2(0, 0.15)]), Vector3(0.56, 2.98, 0))
	J535._put(brass, _lathe([Vector2(0, -0.15), Vector2(0.075, -0.155), Vector2(0.085, -0.17), Vector2(0.075, -0.185), Vector2(0.03, -0.195), Vector2(0.022, -0.21), Vector2(0, -0.225)]), Vector3(0.56, 2.98, 0))
	for i in 6:      # the cage round the glass
		var a := TAU * i / 6.0; var o := Vector3(cos(a), 0, sin(a)); var c := Vector3(0.56, 2.98, 0); var bars := []; var br := []
		for q: Vector2 in [Vector2(0.115, 0.16), Vector2(0.17, 0.09), Vector2(0.186, 0.0), Vector2(0.155, -0.09), Vector2(0.08, -0.165)]: bars.append(c + o * q.x + Vector3(0, q.y, 0)); br.append(0.006)
		s.stem(2, bars, br, 5)
	J535._put(s.solid[3], _lathe([Vector2(0, 0.155), Vector2(0.105, 0.155), Vector2(0.155, 0.09), Vector2(0.173, 0.03), Vector2(0.172, -0.03), Vector2(0.15, -0.09), Vector2(0.11, -0.13), Vector2(0.07, -0.155), Vector2(0, -0.158)]), Vector3(0.56, 2.98, 0))
	J535._put(s.solid[4], _lathe([Vector2(0, 0.1), Vector2(0.035, 0.09), Vector2(0.045, 0.06), Vector2(0.075, 0.02), Vector2(0.08, -0.015), Vector2(0.062, -0.055), Vector2(0.03, -0.08), Vector2(0, -0.086)]), Vector3(0.56, 2.98, 0))
	# bracket with a brace, a ring and three chains down to the basket's rim
	var iron: SurfaceTool = s.solid[5]; var hook := Vector3(-0.5, 2.44, 0)
	s.stem(5, [Vector3(-0.04, 2.5, 0), Vector3(-0.3, 2.505, 0), Vector3(-0.46, 2.5, 0), Vector3(-0.505, 2.48, 0), hook], [0.014, 0.013, 0.012, 0.01, 0.007], 8)
	s.stem(5, [Vector3(-0.045, 2.32, 0), Vector3(-0.14, 2.35, 0), Vector3(-0.2, 2.42, 0), Vector3(-0.29, 2.49, 0)], [0.01, 0.01, 0.01, 0.009], 8)
	for y: float in [2.32, 2.5]: J535._box(iron, Vector3(0.03, 0.07, 0.05), Vector3(-0.045, y, 0), 0.006)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4; s.stem(5, [hook, Vector3(-0.5 + cos(a) * 0.185, 2.17, sin(a) * 0.185)], [0.004, 0.004], 4)
	var weave := [Vector2(0, 2.14), Vector2(0.17, 2.14), Vector2(0.18, 2.175), Vector2(0.196, 2.18), Vector2(0.202, 2.168), Vector2(0.196, 2.15)]      # woven in rows
	for i in 8:
		var y := 2.142 - i * 0.025; var r := 0.186 * sqrt(maxf(0.05, 1.0 - pow((2.142 - y) / 0.225, 2.2)))
		weave.append(Vector2(r + 0.004, y - 0.006)); weave.append(Vector2(r + 0.004, y - 0.016)); weave.append(Vector2(r - 0.008, y - 0.023))
	weave.append(Vector2(0, 1.932)); J535._put(s.solid[6], _lathe(weave), Vector3(-0.5, 0, 0))
	for i in 5:
		var a := TAU * i / 5.0; s.clump(7, 9, Vector3(-0.5 + cos(a) * 0.12, 2.17, sin(a) * 0.12), Vector3(0.07, 0.055, 0.07), 26, 0.09)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2; s.vine(7, 9, Vector3(-0.5 + cos(a) * 0.185, 2.17, sin(a) * 0.185), Vector3(cos(a), 0, sin(a)), s.rng.randf_range(0.26, 0.48), 0.07)
	for f in [[8, 0.4, 0.11], [10, 1.3, 0.13], [11, 2.3, 0.14], [12, 3.0, 0.12], [13, 3.9, 0.14], [8, 4.7, 0.13], [10, 5.5, 0.12], [8, 1.9, 0.03]]:
		var o := Vector3(cos(f[1]), 0, sin(f[1])); s.flower(f[0], 10 if f[0] != 10 else 11, 7, Vector3(-0.5, 2.255 + s.rng.randf_range(-0.02, 0.02), 0) + o * f[2], 0.05, Vector3(0, 1, 0) + o * 0.5)

# ---- the flower box: hung over the parapet, 1.3 long, its middle at z -0.34
static func _flowerbox(s: Parts, first: bool) -> void:
	var wood: SurfaceTool = s.solid[0]
	for z: float in [-0.52, -0.16]:
		for k in 3: J535._box(wood, Vector3(1.27, 0.103, 0.024), Vector3(0, 0.62 + k * 0.108, z), 0.007)
	for x: float in [-0.625, 0.625]:
		for k in 3: J535._box(wood, Vector3(0.024, 0.103, 0.34), Vector3(x, 0.62 + k * 0.108, -0.34), 0.007)
		for z: float in [-0.522, -0.158]: J535._box(wood, Vector3(0.05, 0.33, 0.028), Vector3(x * 0.99, 0.725, z), 0.008)
	J535._box(wood, Vector3(1.26, 0.03, 0.35), Vector3(0, 0.575, -0.34), 0.008)
	J535._box(wood, Vector3(1.3, 0.022, 0.045), Vector3(0, 0.88, -0.515), 0.007); J535._box(wood, Vector3(1.3, 0.022, 0.045), Vector3(0, 0.88, -0.165), 0.007)
	for x: float in [-0.5, 0.5]:      # two straps over the parapet, the way the old hooks ran
		J535._box(s.solid[1], Vector3(0.036, 0.34, 0.01), Vector3(x, 0.725, -0.54), 0.003); J535._box(s.solid[1], Vector3(0.036, 0.2, 0.01), Vector3(x, 0.94, -0.2), 0.003)
		J535._box(s.solid[1], Vector3(0.036, 0.01, 0.2), Vector3(x, 1.04, -0.105), 0.003); J535._box(s.solid[1], Vector3(0.036, 0.1, 0.01), Vector3(x, 0.99, -0.004), 0.003)
		for y: float in [0.62, 0.83]: J535._bolt(s.solid[1], Vector3(x, y, -0.545), 0.011, 0.007, Vector3.FORWARD)
	J535._box(s.solid[2], Vector3(1.24, 0.05, 0.35), Vector3(0, 0.835, -0.34), 0.01); s.crumbs(2, Vector3(0, 0.855, -0.34), Vector2(0.56, 0.12), 12, 0.1)
	for i in 9:
		var x := -0.56 + i * 0.14; s.clump(3, 4, Vector3(x, 0.94 + s.rng.randf_range(-0.02, 0.02), -0.34 + (0.05 if i % 2 == 0 else -0.05)), Vector3(0.09, 0.07, 0.1), 23, 0.13)
	for i in 11:
		var x := -0.58 + i * 0.116 + s.rng.randf_range(-0.03, 0.03); s.vine(3, 4, Vector3(x, 0.89, -0.52), Vector3(0, 0, -1), (0.3 + 0.42 * maxf(0.0, 1.0 - absf(x) * 1.7)) * s.rng.randf_range(0.8, 1.1), 0.085)
	for i in 17:
		var x := -0.58 + i * 0.0725; var z: float = -0.34 + [-0.13, 0.03, -0.05, 0.11][i % 4]; var o := Vector3(x * 0.3, 1.0, (z + 0.34) * 3.0 - 0.25)
		var which: int = 5 + (i * (2 if first else 1) + int(i / 4.0)) % 3
		s.flower(which, 6 if first and which != 6 else (5 if which != 5 else 7), 3, Vector3(x, 1.06 + s.rng.randf_range(-0.02, 0.05), z), s.rng.randf_range(0.055, 0.075), o)

# ---- the planter: 1.6 square, 0.88 high (stands at half size)
static func _planter(s: Parts) -> void:
	J535._box(s.solid[0], Vector3(1.5, 0.05, 1.5), Vector3(0, 0.085, 0), 0.015)
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.68, 0.68]: J535._box(s.solid[0], Vector3(0.22, 0.09, 0.22), Vector3(x, 0.045, z), 0.02)
	var paint: SurfaceTool = s.solid[1]
	J535._box(paint, Vector3(1.38, 0.62, 1.38), Vector3(0, 0.42, 0), 0.01)
	for k in 4:
		var one := J535._tool()      # one side: posts, rails and a raised panel
		J535._box(one, Vector3(0.13, 0.7, 0.05), Vector3(-0.675, 0.455, 0.715), 0.012)
		for y: float in [0.155, 0.755]: J535._box(one, Vector3(1.22, 0.1, 0.05), Vector3(0, y, 0.71), 0.012)
		for x: float in [-0.31, 0.31]: J535._box(one, Vector3(0.5, 0.38, 0.03), Vector3(x, 0.455, 0.7), 0.014)
		J535._box(one, Vector3(0.09, 0.5, 0.045), Vector3(0, 0.455, 0.708), 0.012)
		paint.append_from(one.commit(), 0, Transform3D(Basis(Vector3.UP, k * PI / 2), Vector3.ZERO))
		var rim := J535._tool()
		J535._box(rim, Vector3(1.62, 0.045, 0.13), Vector3(0, 0.857, 0.745), 0.014); J535._box(rim, Vector3(1.54, 0.035, 0.04), Vector3(0, 0.82, 0.75), 0.01)
		for x: float in [-0.675, 0.675]: J535._bolt(rim, Vector3(x, 0.72, 0.74), 0.022, 0.014, Vector3.BACK)
		(s.solid[2] as SurfaceTool).append_from(rim.commit(), 0, Transform3D(Basis(Vector3.UP, k * PI / 2), Vector3.ZERO))
	J535._box(s.solid[3], Vector3(1.4, 0.06, 1.4), Vector3(0, 0.79, 0), 0.01); s.crumbs(3, Vector3(0, 0.818, 0), Vector2(0.6, 0.6), 34, 0.2)
	s.clump(5, 4, Vector3(0, 1.22, 0), Vector3(0.3, 0.32, 0.3), 110, 0.2)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3; s.clump(5, 4, Vector3(cos(a) * 0.38, 1.0 + (i % 2) * 0.05, sin(a) * 0.38), Vector3(0.21, 0.2, 0.21), 64, 0.19)
	for i in 14:
		var a := i * 2.39996; var q := 0.52 - 0.02 * i; var y := 1.18 + 0.026 * i; var o := Vector3(cos(a), 0, sin(a))
		s.flower(6 if i % 2 == 0 else 7, 7 if i % 2 == 0 else 6, 5, o * q + Vector3(0, y, 0), 0.1, o * (0.9 - i * 0.05) + Vector3(0, 1, 0))
