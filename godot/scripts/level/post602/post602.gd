extends RefCounted
## post602 (`--no-post602` leaves it out; PC only): the poster boards at the cableway and barge stops (rt_poster_board) and
## the freight gantries' steel (rt_sign_gantry). The posters were a block, a faceted ball and a bar each; the gantry's bracing
## was loose bars that missed the tubes and ran out past the end, its lamps short drums. Now: three printed travel pictures
## (the islands, the cable car, the balloon barge; no lettering) in a framed board with a folded hood; round tubes braced corner to
## corner, a grated catwalk, clamps that carry the sign, floodlights in housings. The sign's own faces and edges and the
## lamps' lenses are the old ones. Each surface keeps its place, size, colour, material and order.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-post602") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const T600 := preload("res://scripts/level/tram600/tram600.gd")
const SURFACES := {"rt_poster_board": 10, "rt_sign_gantry": 7}
const NAVY := 0; const DARK := 1; const BRASS := 2; const BLUE := 3; const GREEN := 4; const CREAM := 5; const GOLD := 6; const RED := 7; const PLUM := 8; const TEAL := 9
static var _made := {}

static func shape(path: String, old: ArrayMesh) -> ArrayMesh:
	var key := path.get_file().get_basename()
	if not ON or old == null or not SURFACES.has(key) or old.get_surface_count() != SURFACES[key]: return old
	if not _made.has(key):
		_made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("post602 " + key, func() -> Mesh:     # load614: kept on disk
			var s := T600.Parts.new(SURFACES[key])
			if key == "rt_poster_board": _board(s)
			else: _gantry(s)
			return s.mesh(old), preload("res://scripts/level/load614/load614_mesh.gd").mats(old))
		T600._shadows(old, _made[key])
	return _made[key]

# ------------------------------------------------------------------ the poster board
static func _board(s) -> void:
	var iron: SurfaceTool = s.solid[NAVY]; var brass: SurfaceTool = s.solid[BRASS]
	var nut := T600._lathe([Vector2(0, 0.02), Vector2(0.008, 0.019), Vector2(0.013, 0.01), Vector2(0.013, 0.0), Vector2(0, 0.0)])
	for x: float in [-0.75, 0.75]:
		J535._box(iron, Vector3(0.08, 2.18, 0.08), Vector3(x, 1.09, 0), 0.012)
		J535._box(iron, Vector3(0.18, 0.016, 0.18), Vector3(x, 0.008, 0), 0.005)
		J535._box(iron, Vector3(0.1, 0.07, 0.1), Vector3(x, 0.05, 0), 0.012)
		for i in 4: J535._put(brass, nut, Vector3(x + (0.066 if i % 2 else -0.066), 0.016, 0.066 if i > 1 else -0.066))
	J535._box(s.solid[DARK], Vector3(1.44, 1.16, 0.056), Vector3(0, 1.5, 0), 0.004)
	for y: float in [0.955, 2.045]: J535._box(iron, Vector3(1.44, 0.075, 0.11), Vector3(0, y, 0), 0.012)
	for x: float in [-0.25, 0.25]: J535._box(iron, Vector3(0.046, 1.02, 0.1), Vector3(x, 1.5, 0), 0.01)
	# the hood: folded sheet with standing seams, on two arms
	J535._prism(brass, [Vector2(-0.12, 2.118), Vector2(-0.12, 2.135), Vector2(0, 2.2), Vector2(0.12, 2.135), Vector2(0.12, 2.118)], 0.87, 0.86)
	for i in 9:
		var x := -0.84 + i * 0.21
		for z: float in [-0.12, 0.12]: J535._rod(brass, Vector3(x, 2.139, z), Vector3(x, 2.203, 0), 0.007)
	s.stem(BRASS, [Vector3(-0.875, 2.203, 0), Vector3(-0.87, 2.203, 0), Vector3(0.87, 2.203, 0), Vector3(0.875, 2.203, 0)], [0.0, 0.013, 0.013, 0.0], 8)
	# the three sheets, a pin in each corner
	var sheet := {-0.5: BLUE, 0.0: GOLD, 0.5: PLUM}
	for x: float in sheet:
		J535._box(s.solid[sheet[x]], Vector3(0.44, 1.0, 0.082), Vector3(x, 1.5, 0), 0.002)
		for u: float in [-0.198, 0.198]:
			for v: float in [1.025, 1.975]:
				for z: float in [-1.0, 1.0]: brass.append_from(nut, 0, Transform3D(Basis(Vector3.RIGHT, z * PI / 2).scaled(Vector3.ONE * 0.6), Vector3(x + u, v, z * 0.041)))
		var a := 0.017; var u0 := 0.195; var v0 := 1.055; var v1 := 1.945      # the printed margin
		for q: Array in [[-u0, v0, u0, v0 + a * 0.5], [-u0, v1 - a * 0.5, u0, v1], [-u0, v0, -u0 + a * 0.5, v1], [u0 - a * 0.5, v0, u0, v1]]:
			_print(s, CREAM, _rect(x + q[0], q[1], x + q[2], q[3]), 0)
	_islands(s, -0.5); _cable_car(s, 0.0); _barge(s, 0.5)

## The Sky Islands: a green hill with trees on a hanging rock, sun and cloud behind.
static func _islands(s, x: float) -> void:
	_print(s, GOLD, _oval(x + 0.07, 1.74, 0.085, 0.085), 0)
	_print(s, CREAM, _cloud(x - 0.075, 1.76, 0.075), 1)
	_print(s, DARK, _at(x, 1.46, [[-0.165, 0.0], [0.165, 0.0], [0.13, -0.06], [0.1, -0.075], [0.075, -0.15], [0.035, -0.17], [0.01, -0.25], [-0.03, -0.2], [-0.06, -0.12], [-0.1, -0.095], [-0.13, -0.04]]), 1)
	_print(s, GREEN, _at(x, 1.46, [[-0.175, -0.015], [-0.12, -0.03], [-0.07, -0.012], [-0.01, -0.035], [0.06, -0.01], [0.12, -0.028], [0.175, -0.012], [0.165, 0.015], [0.12, 0.035], [0.06, 0.07], [0.0, 0.085], [-0.06, 0.065], [-0.11, 0.03], [-0.16, 0.015]]), 2)
	for t: Array in [[-0.055, 0.05, 1.0], [0.02, 0.075, 1.35], [0.09, 0.045, 0.85]]:
		_print(s, DARK, _rect(x + t[0] - 0.004, 1.46 + t[1] - 0.01, x + t[0] + 0.004, 1.46 + t[1] + 0.05 * t[2]), 1)
		_print(s, GREEN, _at(x + t[0], 1.46 + t[1] + 0.02, [[-0.032 * t[2], 0.0], [0.032 * t[2], 0.0], [0.012 * t[2], 0.045 * t[2]], [0.02 * t[2], 0.045 * t[2]], [0.0, 0.1 * t[2]], [-0.02 * t[2], 0.045 * t[2]], [-0.012 * t[2], 0.045 * t[2]]]), 3)
	_print(s, CREAM, _cloud(x + 0.07, 1.2, 0.095), 2)

## The cable car: a cabin on its line across a big red sun.
static func _cable_car(s, x: float) -> void:
	_print(s, RED, _oval(x, 1.62, 0.15, 0.15), 0)
	for i in 3: _print(s, GOLD, _rect(x - 0.16, 1.5 + i * 0.028, x + 0.16, 1.507 + i * 0.028 - i * 0.002), 1)
	_print(s, DARK, _at(x, 0, [[-0.186, 1.752], [0.186, 1.832], [0.186, 1.839], [-0.186, 1.759]]), 2)
	_print(s, DARK, _rect(x - 0.004, 1.62, x + 0.004, 1.8), 2)
	_print(s, DARK, _at(x, 1.795, [[-0.035, -0.012], [0.035, 0.003], [0.033, 0.016], [-0.037, 0.001]]), 3)
	_print(s, DARK, _at(x, 1.5, [[-0.085, 0.02], [-0.07, 0.0], [0.07, 0.0], [0.085, 0.02], [0.085, 0.115], [0.065, 0.135], [-0.065, 0.135], [-0.085, 0.115]]), 3)
	for u: float in [-0.05, 0.0, 0.05]: _print(s, CREAM, _rect(x + u - 0.019, 1.555, x + u + 0.019, 1.612), 4)
	_print(s, RED, _rect(x - 0.085, 1.525, x + 0.085, 1.538), 4)
	_print(s, CREAM, _cloud(x - 0.07, 1.33, 0.1), 2)
	_print(s, DARK, _at(x, 1.08, [[-0.186, 0.0], [0.186, 0.0], [0.186, 0.09], [0.13, 0.14], [0.09, 0.105], [0.03, 0.19], [-0.02, 0.12], [-0.08, 0.075], [-0.13, 0.12], [-0.186, 0.06]]), 3)

## The balloon barge under the stars.
static func _barge(s, x: float) -> void:
	for p: Array in [[-0.15, 1.88], [-0.06, 1.91], [0.14, 1.86], [0.05, 1.89], [-0.165, 1.62], [0.165, 1.55], [0.13, 1.28], [-0.14, 1.3]]:
		_print(s, GOLD, _star(x + p[0], p[1], 0.011), 0)
	_print(s, TEAL, _oval(x, 1.67, 0.165, 0.115), 1)
	for q: Array in [[0.42, 0.72], [-0.15, 0.15], [-0.72, -0.42]]: _print(s, CREAM, _gore(x, 1.67, 0.165, 0.115, q[0], q[1]), 2)
	for u: float in [-0.09, -0.03, 0.03, 0.09]: _print(s, CREAM, _at(x, 0, [[u * 1.2 - 0.002, 1.58], [u * 1.2 + 0.002, 1.58], [u + 0.002, 1.44], [u - 0.002, 1.44]]), 0)
	_print(s, DARK, _at(x, 1.35, [[-0.12, 0.1], [-0.1, 0.03], [-0.06, 0.0], [0.07, 0.0], [0.11, 0.035], [0.14, 0.1]]), 3)
	_print(s, TEAL, _at(x, 1.35, [[-0.115, 0.085], [-0.109, 0.062], [0.122, 0.062], [0.133, 0.085]]), 4)
	for i in 5: _print(s, GOLD, _oval(x - 0.066 + i * 0.036, 1.386, 0.008, 0.008), 4)
	_print(s, CREAM, _cloud(x - 0.05, 1.2, 0.12), 2); _print(s, CREAM, _cloud(x + 0.1, 1.14, 0.08), 3)

## One flat colour printed on both sides of the board; `up` stacks later colours over earlier ones.
static func _print(s, colour: int, line: PackedVector2Array, up: int) -> void:
	var tri := Geometry2D.triangulate_polygon(line); var one := J535._tool()
	for side: float in [1.0, -1.0]:
		for i in range(0, tri.size(), 3):
			var a := line[tri[i]]; var b := line[tri[i + 1]]; var c := line[tri[i + 2]]
			if ((b - a).cross(c - a) > 0.0) == (side > 0.0): var t := b; b = c; c = t      # corners run clockwise to the eye
			for p: Vector2 in [a, b, c]: one.set_normal(Vector3(0, 0, side)); one.set_uv(p); one.add_vertex(Vector3(p.x, p.y, side * (0.0425 + up * 0.0025)))
	one.index(); (s.solid[colour] as SurfaceTool).append_from(one.commit(), 0, Transform3D.IDENTITY)

static func _at(x: float, y: float, line: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in line: out.append(Vector2(x + p[0], y + p[1]))
	return out
static func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
static func _oval(x: float, y: float, rx: float, ry: float) -> PackedVector2Array:
	var out := PackedVector2Array(); var n := 40 if rx > 0.05 else 12
	for i in n: out.append(Vector2(x + rx * cos(TAU * i / n), y + ry * sin(TAU * i / n)))
	return out
static func _star(x: float, y: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 8: out.append(Vector2(x, y) + Vector2.from_angle(PI / 2 + TAU * i / 8.0) * (r if i % 2 == 0 else r * 0.35))
	return out
## A flat-bottomed cloud of three humps, `w` half as wide.
static func _cloud(x: float, y: float, w: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(x - w, y), Vector2(x + w, y)])
	for h: Array in [[0.62, 0.0, 0.38, 0.0, 0.62], [0.05, 0.1, 0.5, 0.18, 0.8], [-0.62, 0.0, 0.38, 0.38, 1.0]]:
		for i in 9: var a := PI * lerpf(h[3], h[4], i / 8.0); out.append(Vector2(x + w * (h[0] + h[2] * cos(a)), y + w * (h[1] + 0.02 + h[2] * sin(a))))
	return out
## A stripe of the balloon between two meridians.
static func _gore(x: float, y: float, rx: float, ry: float, m0: float, m1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 15: var a := lerpf(-1.42, 1.42, i / 14.0); out.append(Vector2(x + rx * m1 * cos(a), y + ry * sin(a)))
	for i in 15: var a := lerpf(1.42, -1.42, i / 14.0); out.append(Vector2(x + rx * m0 * cos(a), y + ry * sin(a)))
	return out

# ------------------------------------------------------------------ the freight gantry
static func _gantry(s) -> void:
	var foot: SurfaceTool = s.solid[0]; var gold: SurfaceTool = s.solid[1]; var iron: SurfaceTool = s.solid[2]
	var nut := T600._lathe([Vector2(0, 0.075), Vector2(0.014, 0.073), Vector2(0.016, 0.035), Vector2(0.034, 0.03), Vector2(0.036, 0.0), Vector2(0, 0.0)])
	for x: float in [-4.6, 4.6]:
		J535._box(foot, Vector3(0.8, 0.22, 0.8), Vector3(x, 0.11, 0), 0.03); J535._box(foot, Vector3(0.68, 0.09, 0.68), Vector3(x, 0.255, 0), 0.02)
		J535._box(gold, Vector3(0.6, 0.03, 0.6), Vector3(x, 0.312, 0), 0.008)
		for u: float in [-0.22, 0.22]:
			for z: float in [-0.22, 0.22]:
				J535._put(iron, nut, Vector3(x + u * 0.72, 0.325, z * 1.18))
				s.stem(1, [Vector3(x + u, 0.32, z), Vector3(x + u, 6.16, z)], [0.042, 0.042], 10)
				J535._put(gold, T600._lathe([Vector2(0.036, 0.07), Vector2(0.056, 0.0), Vector2(0, 0.0)]), Vector3(x + u, 0.325, z))
		for i in 9:      # level ties
			var y := 0.5 + i * 0.7
			for q: float in [-0.22, 0.22]:
				s.stem(1, [Vector3(x - 0.22, y, q), Vector3(x + 0.22, y, q)], [0.02, 0.02], 6); s.stem(1, [Vector3(x + q, y, -0.22), Vector3(x + q, y, 0.22)], [0.02, 0.02], 6)
			if i == 8: break
			var k := 1.0 if i % 2 else -1.0      # one brace to a bay, corner to corner, each the other way from the last
			for q: float in [-0.22, 0.22]:
				s.stem(1, [Vector3(x - 0.22 * k, y, q), Vector3(x + 0.22 * k, y + 0.7, q)], [0.018, 0.018], 6); s.stem(1, [Vector3(x + q, y, -0.22 * k), Vector3(x + q, y + 0.7, 0.22 * k)], [0.018, 0.018], 6)
	for y: float in [5.3, 6.1]:
		for z: float in [-0.3, 0.3]:
			s.stem(1, [Vector3(-4.905, y, z), Vector3(-4.9, y, z), Vector3(4.9, y, z), Vector3(4.905, y, z)], [0.0, 0.048, 0.048, 0.0], 10)
			for x: float in [-3.5, 0.0, 3.5]: _collar(gold, Vector3(x, y, z))
	for i in 15:
		var x := -4.9 + i * 0.7
		for y: float in [5.3, 6.1]: s.stem(1, [Vector3(x, y, -0.3), Vector3(x, y, 0.3)], [0.018, 0.018], 6)
		if i == 14: break
		var a := 5.3 if i % 2 == 0 else 6.1
		for z: float in [-0.3, 0.3]: s.stem(1, [Vector3(x, a, z), Vector3(x + 0.7, 11.4 - a, z)], [0.02, 0.02], 6)
	# the catwalk: bars across an angle-iron frame, hung on brackets
	for z: float in [-1.075, -0.425]: J535._box(iron, Vector3(8.6, 0.075, 0.03), Vector3(0, 5.2375, z), 0.006)
	for i in 72: J535._box(iron, Vector3(0.03, 0.03, 0.62), Vector3(-4.26 + i * 0.12, 5.253, -0.75), 0.004)
	for i in 7:
		var x := -4.2 + i * 1.4
		J535._box(iron, Vector3(0.05, 0.06, 0.8), Vector3(x, 5.2, -0.7), 0.01); J535._rod(iron, Vector3(x, 5.2, -1.02), Vector3(x, 5.3, -0.32), 0.012)
	# clamps between the truss and the sign's back
	for x: float in [-2.8, -1.4, 0.0, 1.4, 2.8]:
		for y: float in [5.3, 6.1]: J535._box(iron, Vector3(0.12, 0.13, 0.11), Vector3(x, y, 0.33), 0.015)
	# floodlights on bent arms, the lens in a housing
	for x: float in [-2.2, 0.0, 2.2]:
		s.stem(2, [Vector3(x, 6.1, 0.3), Vector3(x, 6.3, 0.36), Vector3(x, 6.45, 0.5), Vector3(x, 6.53, 0.7), Vector3(x, 6.55, 0.86)], [0.024, 0.024, 0.024, 0.024, 0.024], 8)
		J535._box(iron, Vector3(0.3, 0.16, 0.17), Vector3(x, 6.55, 0.945), 0.04)
		for y: float in [6.496, 6.604]: J535._box(iron, Vector3(0.3, 0.03, 0.06), Vector3(x, y, 1.045), 0.008)
		for u: float in [-0.127, 0.127]: J535._box(iron, Vector3(0.045, 0.11, 0.06), Vector3(x + u, 6.55, 1.045), 0.008)
		J535._box(iron, Vector3(0.32, 0.012, 0.13), Vector3(x, 6.63, 1.06), 0.004)
		for i in 6: J535._box(iron, Vector3(0.01, 0.13, 0.05), Vector3(x - 0.1 + i * 0.04, 6.55, 0.84), 0.003)

## A bolted joint round a tube that lies along x.
static func _collar(st: SurfaceTool, at: Vector3) -> void:
	st.append_from(T600._lathe([Vector2(0.03, 0.03), Vector2(0.066, 0.028), Vector2(0.07, 0.006), Vector2(0.062, 0.0), Vector2(0.07, -0.006), Vector2(0.066, -0.028), Vector2(0.03, -0.03)]), 0, Transform3D(Basis(Vector3.BACK, PI / 2), at))
