extends RefCounted
## gate599 (`--no-gate599` leaves it out; PC only): the two gateways of the Lantern Bridge (rt_lantern_gate), which Vesk
## walks under. The roof was a stair of flat slabs with a brass ball hovering over each end, posts were eight-sided and the
## lanterns plain glowing balls. Now: one sweeping tiled roof on rafters, finials that stand on the ridge, round posts,
## curved brackets, ribbed paper lanterns with tassels. Each surface keeps its place, size, colour, material and order, and
## nothing stands in front of the painted names.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gate599") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const P596 := preload("res://scripts/level/posy596/posy596.gd")
const HALF := 5.0      # half the roof's length
static var _made: Mesh

static func shape(path: String, old: Mesh) -> Mesh:
	if not ON or old == null or not path.contains("rt_lantern_gate") or old.get_surface_count() != 8: return old
	if _made == null:
		var s := P596.Parts.new(8, 599)
		_frame(s); _roof(s)
		var l := P596.Parts.new(8, 1); _lantern(l, 0.0)
		for z: float in [-2.6, 2.6]:
			for i: int in [4, 7]: (s.solid[i] as SurfaceTool).append_from(l.solid[i].commit(), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
		_made = s.mesh(old); P596._shadows(old, _made)
	return _made

static func _frame(s) -> void:
	var red: SurfaceTool = s.solid[2]; var brass: SurfaceTool = s.solid[3]; var dark: SurfaceTool = s.solid[4]
	for k: float in [1.0, -1.0]:
		var z := k * 3.7
		J535._box(s.solid[0], Vector3(0.9, 0.3, 0.9), Vector3(0, 0.15, z), 0.03); J535._box(s.solid[0], Vector3(0.82, 0.21, 0.82), Vector3(0, 0.395, z), 0.04)
		J535._put(s.solid[1], P596._lathe([Vector2(0, 0.68), Vector2(0.27, 0.68), Vector2(0.31, 0.665), Vector2(0.345, 0.62), Vector2(0.35, 0.57), Vector2(0.335, 0.52), Vector2(0.3, 0.49), Vector2(0, 0.48)]), Vector3(0, 0, z))
		J535._put(red, P596._lathe([Vector2(0, 5.8), Vector2(0.2, 5.8), Vector2(0.205, 4.9), Vector2(0.222, 3.4), Vector2(0.232, 2.0), Vector2(0.234, 1.2), Vector2(0.228, 0.62), Vector2(0, 0.6)]), Vector3(0, 0, z))
		for y: float in [1.1, 5.1]:
			var r := 0.0 if y < 2.0 else -0.024
			J535._put(brass, P596._lathe([Vector2(0.2, 0.05), Vector2(0.25 + r, 0.05), Vector2(0.262 + r, 0.038), Vector2(0.25 + r, 0.026), Vector2(0.255 + r, 0.018), Vector2(0.255 + r, -0.018), Vector2(0.25 + r, -0.026), Vector2(0.262 + r, -0.038), Vector2(0.25 + r, -0.05), Vector2(0.2, -0.05)]), Vector3(0, y, z))
		# the bracket under the big beam, a quarter curve
		var one := J535._tool()
		for i in 7:
			var a0 := PI / 2 * i / 7.0; var a1 := PI / 2 * (i + 1) / 7.0; var q := []
			for v: Array in [[a0, 0.0], [a1, 0.0], [a1, 1.0], [a0, 1.0]]:
				var fat := 0.055 + 0.03 * sin(2.0 * float(v[0])); var rr := 0.78 + (fat if v[1] > 0.5 else -fat); q.append(Vector2(k * (2.74 + rr * sin(v[0])), 5.4 - 0.82 * (1.0 - cos(v[0])) + (fat if v[1] > 0.5 else -fat) * -cos(v[0])))
			J535._prism(one, q, 0.055, 0.055)
		one.index(); dark.append_from(one.commit(), 0, Transform3D.IDENTITY)
		for x: float in [0.14, -0.14]: J535._box(dark, Vector3(0.07, 0.16, 0.12), Vector3(x, 4.94, k * 3.94), 0.015)      # wedges that lock the tie beam
		J535._box(red, Vector3(0.46, 0.46, 0.09), Vector3(0, 5.55, k * 4.36), 0.02)
	J535._box(red, Vector3(0.42, 0.38, 8.7), Vector3(0, 5.57, 0), 0.03); J535._box(red, Vector3(0.36, 0.06, 8.5), Vector3(0, 5.37, 0), 0.015)
	J535._box(dark, Vector3(0.34, 0.3, 7.9), Vector3(0, 4.75, 0), 0.035)
	J535._box(dark, Vector3(0.14, 0.9, 2.6), Vector3(0, 5.0, 0), 0.02)
	for z: float in [-2.6, -1.33, 1.33, 2.6]:      # the old middle one stood in front of the painted name
		J535._box(brass, Vector3(0.22 if absf(z) < 2.0 else 0.26, 0.3, 0.14), Vector3(0, 5.13, z), 0.02)
		if absf(z) > 2.0: J535._box(brass, Vector3(0.3, 0.06, 0.2), Vector3(0, 5.31, z), 0.015); J535._box(brass, Vector3(0.3, 0.05, 0.2), Vector3(0, 4.93, z), 0.015)
	for x: float in [0.09, -0.09]: J535._box(brass, Vector3(0.04, 0.84, 2.52), Vector3(x, 5.0, 0), 0.012)      # the name board, the same brass as before
	J535._box(s.solid[6], Vector3(0.17, 0.78, 2.46), Vector3(0, 5.0, 0), 0.01)

## The roof's top at `x` out from the ridge and `z` along it: it hangs in a curve and its ends sweep up.
static func _top(x: float, z: float) -> Vector3:
	var t := absf(x) / 0.8; return Vector3(x, 6.12 + 0.5 * pow(absf(z) / HALF, 3.0) - 0.42 * (1.4 * t - 0.4 * t * t) + 0.05 * t * pow(absf(z) / HALF, 4.0), z)

static func _roof(s) -> void:
	var tile: SurfaceTool = s.solid[5]; var skin := J535._tool(); var edge := J535._tool(); var n := 24
	for k: float in [1.0, -1.0]:
		for j in n:
			var z0 := -HALF + 2.0 * HALF * j / n; var z1 := -HALF + 2.0 * HALF * (j + 1) / n
			for i in 4:
				var x0 := k * 0.2 * i; var x1 := k * 0.2 * (i + 1)
				for side: float in [0.0, -0.05]:
					var q := [[x0, z0], [x1, z0], [x1, z1], [x0, z1]]
					for v in ([0, 1, 2, 0, 2, 3] if (k > 0.0) == (side == 0.0) else [0, 2, 1, 0, 3, 2]):
						var x: float = q[v][0]; var z: float = q[v][1]; var nn := (_top(x + 0.02 * k, z) - _top(x, z)).cross(_top(x, minf(z + 0.02, HALF)) - _top(x, z - 0.02)).normalized()
						if nn.y < 0.0: nn = -nn
						skin.set_normal(nn if side == 0.0 else -nn); skin.set_uv(Vector2(z, x)); skin.add_vertex(_top(x, z) + Vector3(0, side, 0))
			# the eave's edge
			J535._face(edge, [_top(k * 0.8, z0), _top(k * 0.8, z1), _top(k * 0.8, z1) - Vector3(0, 0.05, 0), _top(k * 0.8, z0) - Vector3(0, 0.05, 0)], Vector3(k, 0, 0))
		for i in 4:
			for e: float in [HALF, -HALF]: J535._face(edge, [_top(k * 0.2 * i, e), _top(k * 0.2 * (i + 1), e), _top(k * 0.2 * (i + 1), e) - Vector3(0, 0.05, 0), _top(k * 0.2 * i, e) - Vector3(0, 0.05, 0)], Vector3(0, 0, e / HALF))
		for j in 33:      # rows of round tiles from ridge to eave, each closed with a round end
			var z := -4.88 + j * 0.305; var pts := []; var rad := []
			for i in 5: pts.append(_top(k * (0.05 + 0.193 * i), z) + Vector3(0, 0.008, 0)); rad.append(0.05)
			var tip: Vector3 = pts[4]; var x := (tip - (pts[3] as Vector3)).normalized()
			for e in [[0.002, 0.059], [0.022, 0.055], [0.026, 0.0]]: pts.append(tip + x * float(e[0])); rad.append(e[1])
			s.stem(5, pts, rad, 6)
		for j in 17:      # rafters under it
			var z := -4.64 + j * 0.58; var a := _top(k * 0.12, z) - Vector3(0, 0.09, 0); var b := _top(k * 0.75, z) - Vector3(0, 0.085, 0); var d := (b - a).normalized(); var box := J535._tool()
			J535._box(box, Vector3(a.distance_to(b), 0.07, 0.06), Vector3.ZERO, 0.01)
			(s.solid[4] as SurfaceTool).append_from(box.commit(), 0, Transform3D(Basis(d, Vector3.BACK.cross(d), Vector3.BACK), (a + b) * 0.5))
	skin.index(); tile.append_from(skin.commit(), 0, Transform3D.IDENTITY); tile.append_from(edge.commit(), 0, Transform3D.IDENTITY)
	# the ridge: a flat course with a round one on it, swept with the roof
	var low := []; var top := []; var r0 := []; var r1 := []
	for j in 25:
		var z := -HALF - 0.01 + (2.0 * HALF + 0.02) * j / 24.0; var y := _top(0, clampf(z, -HALF, HALF)).y
		low.append(Vector3(0, y + 0.03, z)); r0.append(0.1); top.append(Vector3(0, y + 0.115, z)); r1.append(0.065)
	s.stem(5, low, r0, 8); s.stem(5, top, r1, 8)
	for k: float in [1.0, -1.0]:
		var y := _top(0, HALF).y
		var face := P596._lathe([Vector2(0, 0.05), Vector2(0.05, 0.045), Vector2(0.07, 0.025), Vector2(0.12, 0.03), Vector2(0.15, 0.015), Vector2(0.155, -0.02), Vector2(0, -0.04)])
		tile.append_from(face, 0, Transform3D(Basis(Vector3.RIGHT, k * PI / 2), Vector3(0, y + 0.06, k * 5.0)))
		J535._put(s.solid[3], P596._lathe([Vector2(0, 0.24), Vector2(0.012, 0.225), Vector2(0.03, 0.17), Vector2(0.085, 0.12), Vector2(0.125, 0.05), Vector2(0.12, -0.01), Vector2(0.08, -0.06), Vector2(0.05, -0.08), Vector2(0.075, -0.1), Vector2(0.08, -0.12), Vector2(0.05, -0.16), Vector2(0, -0.16)]), Vector3(0, y + 0.29, k * 4.9))
	# a barge board closes each open end
	for e: float in [HALF - 0.05, -HALF + 0.05]:
		for k: float in [1.0, -1.0]:
			var line := []
			for i in 6: line.append(_top(k * 0.155 * i, e) - Vector3(0, 0.05, 0))
			for i in 5:
				var a: Vector3 = line[i]; var b: Vector3 = line[i + 1]; var d := (b - a).normalized(); var box := J535._tool(); J535._box(box, Vector3(a.distance_to(b) + 0.012, 0.13, 0.05), Vector3(0, -0.06, 0), 0.006)
				(s.solid[4] as SurfaceTool).append_from(box.commit(), 0, Transform3D(Basis(d, Vector3.BACK.cross(d), Vector3.BACK), (a + b) * 0.5))

## A paper lantern: soft pleats between thin hoops, a turned cap and foot, a tassel.
static func _lantern(s, z: float) -> void:
	var line := []; var n := 27
	for i in n:
		var t := float(i) / (n - 1); var y := lerpf(0.34, -0.34, t); var pleat: float = [0.0, 0.7, 0.7][i % 3]
		line.append(Vector2(0.13 + 0.19 * pow(sin(PI * lerpf(0.06, 0.94, t)), 0.62) - 0.012 * (1.0 - pleat), y))
	line.push_front(Vector2(0, 0.34)); line.append(Vector2(0, -0.34))
	J535._put(s.solid[7], P596._lathe(line), Vector3(0, 3.9, z))
	for i in range(3, n - 1, 3):
		var p: Vector2 = line[i + 1]; var pts := []; var rad := []
		for j in 21: pts.append(Vector3(cos(TAU * j / 20.0) * (p.x + 0.002), 3.9 + p.y, z + sin(TAU * j / 20.0) * (p.x + 0.002))); rad.append(0.006)
		s.stem(4, pts, rad, 3)
	J535._put(s.solid[4], P596._lathe([Vector2(0, 0.08), Vector2(0.03, 0.075), Vector2(0.05, 0.045), Vector2(0.13, 0.03), Vector2(0.165, 0.015), Vector2(0.165, -0.02), Vector2(0.14, -0.035), Vector2(0, -0.035)]), Vector3(0, 4.225, z))
	J535._put(s.solid[4], P596._lathe([Vector2(0, 0.03), Vector2(0.14, 0.03), Vector2(0.16, 0.015), Vector2(0.155, -0.015), Vector2(0.1, -0.03), Vector2(0.03, -0.045), Vector2(0, -0.045)]), Vector3(0, 3.565, z))
	s.stem(4, [Vector3(0, 4.62, z), Vector3(0, 4.29, z)], [0.014, 0.014], 6)
	J535._put(s.solid[4], P596._lathe([Vector2(0, 0.06), Vector2(0.012, 0.055), Vector2(0.012, 0.03), Vector2(0.028, 0.018), Vector2(0.03, 0.0), Vector2(0.018, -0.012), Vector2(0.024, -0.03), Vector2(0.034, -0.15), Vector2(0, -0.15)]), Vector3(0, 3.48, z))
