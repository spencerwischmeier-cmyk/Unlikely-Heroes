extends RefCounted
## wire606: the last bare pieces in the wall and pier dressing of Dock Plaza and the Cargo Docks (look64), after trim530.
## The cable pipe over a fuse box missed the box and its own other half: now one pipe, bent round the corners, clipped to the
## wall and run into it. Drainpipes get sockets, brackets, a rain head and a turned-out foot; kerb strips are two cast stones
## with a joint, chips and painted stripes; wall lamps hang from a curved iron and, like the lamp posts', sit in a cage;
## the striped rail plates have their stripes on the plate. Same places, sizes, colours, glow, and no colliders.
## PC tier only, `--no-wire606` turns it off. `K` is look64's _k(), as in trim530. No random number is drawn here.
const Trim := preload("res://scripts/level/trim530/trim530.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")

const INK := Color(0.13, 0.13, 0.14)
const YELLOW := Color(0.95, 0.78, 0.2)

static var ON := not OS.get_cmdline_user_args().has("--no-wire606")

static func on() -> bool:
	return ON and Trim.on()

# ------------------------------------------------------------------ pipes on the wall
## the cable pipe of the fuse box at `x`: up from its gland, along at `top`, into the wall
static func conduit(K: Dictionary, T: Transform3D, x: float, top: float) -> void:
	K.add.call(_once("w_conduit%.2f" % top, _conduit.bind(top)), K.tint, T * Trim._at(Vector3(x, 0, 0)), Color(0.2, 0.2, 0.215))

static func _conduit(top: float) -> Mesh:
	var z := 0.06; var a := -0.12; var b := 1.35
	var p := [[_tube(_bent([Vector3(a, 1.4, z), Vector3(a, top, z), Vector3(b, top, z), Vector3(b, top, -0.02)], [0.13, 0.05]), 0.024, 10), Trim._at(), 0.62]]
	for q in [[Vector3(a, 1.47, z), 0.0], [Vector3(a, top - 0.15, z), 0.0], [Vector3(a + 0.15, top, z), PI / 2], [Vector3(0.62, top, z), PI / 2]]:
		p.append([Look501._lathe("w_sleeve", [0.024, -0.034, 0.031, -0.03, 0.031, 0.03, 0.024, 0.034], 12), Trim._at(q[0], Vector3(0, 0, q[1])), 1.0])
	var y := 1.78
	while y < top - 0.3: p.append_array(_saddle(Trim._at(Vector3(a, y, 0)))); y += 0.62
	for x in [0.34, 0.95]: p.append_array(_saddle(Trim._at(Vector3(x, top, 0), Vector3(0, 0, PI / 2))))
	p.append([Look501._lathe("w_rose", [0.05, 0.0, 0.05, 0.007, 0.034, 0.012, 0.024, 0.013], 14), Trim._at(Vector3(b, top, 0), Vector3(PI / 2, 0, 0)), 0.9])
	return Trim._join(p)

## the clip that holds a cable pipe off the wall
static func _saddle(at: Transform3D) -> Array:
	var p := [[Trim._soft(Vector3(0.042, 0.017, 0.004), 0.002), at * Trim._at(Vector3(0, 0, 0.004)), 0.9],
		[Trim._bx(0.03, 0.02, 0.034), at * Trim._at(Vector3(0, 0, 0.02)), 0.7],
		[Look501._lathe("w_strap", [0.024, -0.013, 0.029, -0.012, 0.029, 0.012, 0.024, 0.013], 12), at * Trim._at(Vector3(0, 0, 0.06)), 1.0]]
	for s in [-1.0, 1.0]: p.append([Trim._bolt(), at * Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)).scaled(Vector3.ONE * 0.6), Vector3(s * 0.031, 0, 0.007)), 1.0])
	return p

static func drain(K: Dictionary, T: Transform3D, hp: float) -> void:
	K.add.call(_once("w_drain%.2f" % hp, _drain.bind(hp)), TK.mat("iron"), T)
	K.add.call(_once("w_shoe", _shoe), TK.mat("brass"), T)

static func _drain(hp: float) -> Mesh:
	var c := Vector3(0, 0, 0.14)
	var p := [[Look501._lathe("w_shaft%.2f" % hp, [0.062, 0.38, 0.062, hp - 0.2], 16), Trim._at(c), 1.0],
		[Look501._lathe("w_head", [0.062, -0.26, 0.076, -0.25, 0.076, -0.215, 0.066, -0.205, 0.074, -0.17, 0.116, -0.09, 0.126, -0.075, 0.126, -0.02, 0.134, -0.015, 0.134, 0.0, 0.122, 0.0, 0.112, -0.05, 0.0, -0.09], 20), Trim._at(c + Vector3(0, hp, 0)), 1.0]]
	var y := 0.4
	while y < hp - 0.3:
		p.append([Look501._lathe("w_socket", [0.062, -0.075, 0.074, -0.07, 0.074, 0.02, 0.084, 0.03, 0.084, 0.055, 0.062, 0.06], 18), Trim._at(c + Vector3(0, y, 0)), 1.0])
		p.append([Trim._soft(Vector3(0.095, 0.026, 0.005), 0.0025), Trim._at(Vector3(0, y - 0.02, 0.005)), 1.0])
		p.append([Trim._bx(0.036, 0.03, 0.075), Trim._at(Vector3(0, y - 0.02, 0.042)), 1.0])
		for s in [-1.0, 1.0]: p.append([Trim._bolt(), Trim._at(Vector3(s * 0.07, y - 0.02, 0.009), Vector3(PI / 2, 0, 0)), 1.0])
		y += 1.3
	return Trim._join(p)

## the foot that throws the water off the wall
static func _shoe() -> Mesh:
	var pts := _bent([Vector3(0, 0.42, 0.14), Vector3(0, 0.17, 0.14), Vector3(0, 0.12, 0.45)], [0.13])
	var tip: Vector3 = pts[-1]; var way: Vector3 = (tip - (pts[-2] as Vector3)).normalized()
	var lip := Transform3D(Basis(Quaternion(Vector3.UP, way)), tip)
	return Trim._join([[_tube(pts, 0.06, 16), Trim._at(), 1.0],
		[Look501._lathe("w_mouth", [0.06, -0.03, 0.07, -0.024, 0.071, -0.002, 0.066, 0.004, 0.052, 0.002, 0.048, -0.06, 0.0, -0.07], 18), lip, 1.0],
		[Look501._lathe("w_neck", [0.06, -0.03, 0.072, -0.025, 0.072, 0.02, 0.063, 0.028], 18), Trim._at(Vector3(0, 0.36, 0.14)), 1.0]])

# ------------------------------------------------------------------ kerb
static func kerb(K: Dictionary, T: Transform3D, c: Color, striped: bool) -> void:
	K.add.call(_once("w_kerb%d" % int(striped), _kerb.bind(striped)), K.tint, T, c.lightened(0.25))

## two cast stones, end to end. The stripes run across the top and down the face
static func _kerb(striped: bool) -> Mesh:
	var side: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0, 0.107), Vector2(0.09, 0.109), Vector2(0.18, 0.108), Vector2(0.238, 0.107), Vector2(0.264, 0.099), Vector2(0.277, 0.079), Vector2(0.279, 0.045), Vector2(0.279, 0.0)]      # z, y
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half in 2:
		var x0 := -0.7 + half * 0.706; var x1 := x0 + 0.694
		var cols := [x0, x0 + 0.012]
		var ink := []       # is the strip after this column painted dark
		if striped:
			for k in 4:
				var m := -0.555 + k * 0.37
				if m > x0 and m < x1: cols.append_array([m - 0.075, m, m + 0.075])
		for k in 7: var x := x0 + 0.06 + k * 0.096; if cols.all(func(v: float) -> bool: return absf(v - x) > 0.03): cols.append(x)
		cols.append_array([x1 - 0.012, x1]); cols.sort()
		var at := func(i: int, j: int) -> Vector3:
			var x: float = cols[i]; var q := side[j]
			var end := i == 0 or i == cols.size() - 1
			if end: q = Vector2(clampf(q.x, 0.0, 0.268), minf(q.y, 0.098))      # the ends are rounded off, so a joint shows
			else: x = clampf(x + (0.14 - q.x) * 0.5, x0 + 0.012, x1 - 0.012) if striped else x
			if not end and j >= 3 and j <= 6: q -= Vector2(0.55, 0.8) * maxf(0.0, sin(x * 41.0 + half * 2.0) * sin(x * 97.0 + j) - 0.55) * 0.03      # chips
			return Vector3(x, q.y, q.x)
		for i in cols.size() - 1:
			var mid: float = (cols[i] + cols[i + 1]) * 0.5
			var dark := false
			if striped: for k in 4: dark = dark or absf(mid + 0.555 - k * 0.37) < 0.075
			for j in side.size() - 1:
				for e in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
					var v: Vector3 = at.call(i + e[0], j + e[1])
					var g := (0.86 + 0.14 * smoothstep(0.03, 0.1, v.y)) * (0.93 + 0.07 * sin(v.x * 23.0 + v.z * 31.0)) * smoothstep(-0.06, 0.05, v.y)
					st.set_smooth_group(0); st.set_color(INK if dark else Color(g, g, g)); st.add_vertex(v)
		for i in [0, cols.size() - 1]:
			for j in range(1, side.size() - 1):
				for e in ([0, j, j + 1] if i == 0 else [0, j + 1, j]): st.set_smooth_group(1 + int(i > 0)); st.set_color(Color(0.45, 0.45, 0.45)); st.add_vertex(at.call(i, e))
	st.generate_normals(); st.index()
	return Trim._join([[st.commit(), Trim._at(), 1.0]])

# ------------------------------------------------------------------ lamps
static func wall_lamp(K: Dictionary, T: Transform3D, y: float) -> void:
	K.add.call(_once("w_lamp_arm", _arm), TK.mat("iron"), T * Trim._at(Vector3(0, y, 0)))
	lantern(K, T * Trim._at(Vector3(0, y - 0.22, 0.3)))

static func _arm() -> Mesh:
	var p := [[Trim._soft(Vector3(0.045, 0.12, 0.006), 0.003), Trim._at(Vector3(0, 0.06, 0.006)), 1.0],
		[_tube(_bent([Vector3(0, 0.1, 0.01), Vector3(0, 0.22, 0.16), Vector3(0, 0.22, 0.3), Vector3(0, 0.05, 0.3)], [0.11, 0.07]), 0.013, 8), Trim._at(), 1.0],
		[_tube(_bent([Vector3(0, -0.02, 0.01), Vector3(0, 0.03, 0.15), Vector3(0, 0.18, 0.165)], [0.09]), 0.009, 7), Trim._at(), 1.0],
		[Look501._lathe("w_ferrule", [0.013, -0.02, 0.02, -0.016, 0.02, 0.016, 0.013, 0.02], 10), Trim._at(Vector3(0, 0.07, 0.3)), 1.0],
		[_ring(0.018, 0.005), Trim._at(Vector3(0, 0.028, 0.3)), 1.0], [_ring(0.018, 0.005), Trim._at(Vector3(0, 0.0, 0.3), Vector3(0, PI / 2, 0)), 1.0]]
	for v in [-0.03, 0.15]: p.append([Trim._bolt(), Trim._at(Vector3(0, v, 0.011), Vector3(PI / 2, 0, 0)), 1.0])
	return Trim._join(p)

## the glowing globe (0.28 wide, 0.36 tall, round T) in an iron cage with a brass cap
static func lantern(K: Dictionary, T: Transform3D) -> void:
	K.add.call(_once("w_globe", _globe), TK.mat("lantern"), T)
	K.add.call(_once("w_cage", _cage), TK.mat("iron"), T)
	K.add.call(_once("w_cap", _cap), TK.mat("brass"), T)

static func _globe() -> Mesh:
	return Look501._lathe("w_glass", [0.0, -0.168, 0.05, -0.166, 0.082, -0.14, 0.112, -0.09, 0.13, -0.03, 0.132, 0.03, 0.118, 0.09, 0.09, 0.135, 0.06, 0.16, 0.0, 0.165], 20)

static func _cage() -> Mesh:
	var p := []
	for k in 6:
		var a := TAU * k / 6.0
		var pts := []
		for q in [[0.06, 0.165], [0.098, 0.138], [0.126, 0.09], [0.141, 0.03], [0.139, -0.03], [0.12, -0.093], [0.088, -0.146], [0.045, -0.176]]: pts.append(Vector3(cos(a) * q[0], q[1], sin(a) * q[0]))
		p.append([_tube(pts, 0.0055, 5), Trim._at(), 1.0])
	for q in [[0.139, 0.036], [0.112, -0.108]]: p.append([_ring(q[0], 0.005, 24), Trim._at(Vector3(0, q[1], 0), Vector3(PI / 2, 0, 0)), 1.0])
	p.append([Look501._lathe("w_drip", [0.0, -0.215, 0.012, -0.205, 0.014, -0.195, 0.008, -0.186, 0.05, -0.178, 0.055, -0.166, 0.045, -0.16], 14), Trim._at(), 1.0])
	return Trim._join(p)

static func _cap() -> Mesh:
	return Look501._lathe("w_crown", [0.05, 0.145, 0.098, 0.148, 0.1, 0.158, 0.075, 0.172, 0.045, 0.196, 0.024, 0.204, 0.022, 0.214, 0.0, 0.218], 20)

# ------------------------------------------------------------------ rail plate
## the striped plate on a rail (0.6 by 0.18, round T), both faces
static func plate(K: Dictionary, T: Transform3D) -> void:
	K.add.call(_once("w_plate", _plate), K.tint, T, YELLOW)

static func _plate() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 0.294; var hh := 0.084
	var xs := [-0.42]
	for k in 3: xs.append_array([-0.226 + k * 0.18, -0.134 + k * 0.18])
	xs.append(0.42)
	for i in xs.size() - 1:
		for s in [1.0, -1.0]:
			var q := []
			for e in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]: q.append(Vector3(clampf(xs[e[0]] - 0.546 * e[1] * hh, -hw, hw), e[1] * hh, s * 0.004))
			for k in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]): st.set_color(INK if i % 2 else Color.WHITE); st.set_normal(Vector3(0, 0, s)); st.add_vertex(q[k])
	st.index()
	var rim := []
	for c in [[1.0, 1.0, 0.0], [-1.0, 1.0, PI / 2], [-1.0, -1.0, PI], [1.0, -1.0, PI * 1.5]]:
		for k in 4: var a: float = c[2] + k * PI / 6.0; rim.append(Vector3(c[0] * (hw - 0.012) + cos(a) * 0.016, c[1] * (hh - 0.012) + sin(a) * 0.016, 0))
	rim.append(rim[0]); rim.append(rim[1])
	var p := [[st.commit(), Trim._at(), 1.0], [_tube(rim, 0.0075, 6), Trim._at(), 0.8]]
	for x in [-1.0, 1.0]: for s in [0.0, PI]: p.append([Trim._bolt(), Transform3D(Basis.from_euler(Vector3(PI / 2 + s, 0, 0)).scaled(Vector3.ONE * 0.8), Vector3(x * 0.262, 0.0, 0.004 * cos(s))), 0.45])
	return Trim._join(p)

# ------------------------------------------------------------------ helpers
static func _once(key: String, make: Callable) -> Mesh:
	return preload("res://scripts/level/g630/g630.gd").offer(Trim._once(key, make))      # g630: thin rods stay a pixel wide

## `corners` with each inner one rounded by radii[i]
static func _bent(corners: Array, radii: Array) -> Array:
	var out := [corners[0]]
	for i in range(1, corners.size() - 1):
		var c: Vector3 = corners[i]; var a: Vector3 = (corners[i - 1] - c).normalized(); var b: Vector3 = (corners[i + 1] - c).normalized(); var r: float = radii[i - 1]
		for k in 7: var u := k / 6.0; out.append((c + a * r).lerp(c, u).lerp(c.lerp(c + b * r, u), u))
	out.append(corners[-1])
	return out

static func _ring(r: float, thick: float, n := 14) -> Mesh:
	var pts := []
	for i in n + 2: pts.append(Vector3(cos(TAU * i / n) * r, sin(TAU * i / n) * r, 0))
	return _tube(pts, thick, 5)

## a round pipe through `pts`; the ring is carried along the bends, so it never twists
static func _tube(pts: Array, r: float, seg: int) -> Mesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var X := PackedInt32Array()
	var d0: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).normalized()
	var a := d0.cross(Vector3.UP if absf(d0.y) < 0.8 else Vector3.RIGHT).normalized()
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		a = (a - d * a.dot(d)).normalized(); var b := d.cross(a)
		for k in seg + 1:
			var n := a * cos(TAU * k / seg) + b * sin(TAU * k / seg)
			V.append(pts[i] + n * r); N.append(n); U.append(Vector2(float(k) / seg, i))
	for i in pts.size() - 1:
		for k in seg:
			var o := i * (seg + 1) + k
			X.append_array([o, o + seg + 1, o + seg + 2, o, o + seg + 2, o + 1])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = V; ar[Mesh.ARRAY_NORMAL] = N; ar[Mesh.ARRAY_TEX_UV] = U; ar[Mesh.ARRAY_INDEX] = X
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m
