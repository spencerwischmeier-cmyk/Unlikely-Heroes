extends RefCounted
## tree549: the Roof Gardens' giant trees, rope bridge, glass dome and arch hold up close. PC only; `--no-tree549` = off.
## areas/gardens.gd built the Sky Tree and the Lookout Tree from plain cones and discs, their lanterns from glowing blocks
## on a thread, the bridge's ropes from square sticks, and the dome's ribs from boxes. run() goes over the finished pieces
## just before the kit's batches are written and gives each a proper shape. Places, sizes, colours, lights and colliders stay
## the same, every piece keeps its own node (the camera hides pieces one by one), and nothing draws from the kit's random numbers.
const G1032 := preload("res://scripts/level/g1032/g1032.gd")
const Device := preload("res://scripts/device.gd")
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const O895 := preload("res://scripts/level/o895/o895.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-tree549") and Device.tier() == "pc"
static var _nz: FastNoiseLite

static func run(K, G) -> void:
	if not ON: return
	_nz = FastNoiseLite.new(); _nz.seed = 549; _nz.frequency = 1.0; _nz.fractal_type = FastNoiseLite.FRACTAL_NONE
	var fungi := 0
	for c in K.root.get_children():
		if not (c is MeshInstance3D):
			if c is Node3D and c.position.is_equal_approx(G.DOME) and c.get_child_count() > 20: _dome(K, c, G)
			continue
		var cm := c.mesh as CylinderMesh
		if cm == null: continue
		var m: Material = c.material_override
		var p: Vector3 = c.position
		if m == K.bark_mat:
			if cm == K._trunk: continue                         # branches: done with their pads
			if cm.height > 40.0: c.mesh = O895.trunk(trunk(cm.bottom_radius, cm.top_radius, cm.height, 16.0 - p.y if cm.height > 47.0 else 15.0 - p.y, p.x), 113, 29); O895.own(c)
			elif cm.height > 10.0: c.mesh = root_mesh(cm.bottom_radius, cm.top_radius, cm.height, p.x + p.z)
			elif is_equal_approx(cm.height, 0.6): c.mesh = slab(cm.top_radius, cm.bottom_radius, cm.height, p.z)
			elif is_equal_approx(cm.height, 0.5): c.mesh = slab(cm.top_radius, cm.bottom_radius, cm.height, p.y)
			elif cm.bottom_radius < 0.08: c.mesh = rope_post(cm.height)
			elif is_equal_approx(cm.height, 1.2) and cm.bottom_radius > 0.6: c.mesh = stump(cm.bottom_radius, cm.top_radius, cm.height)
		elif m == K.plank_mat and is_equal_approx(cm.height, 0.02): boards(c, cm.top_radius)
		elif m == K.brass_mat and is_equal_approx(cm.height, 1.2): c.mesh = brass_post(cm.height)
		elif m == K.brass_mat and is_equal_approx(cm.height, 1.6) and cm.top_radius < 0.02: c.mesh = thread(cm.height)
		elif is_equal_approx(cm.top_radius, 1.6) and is_equal_approx(cm.height, 0.02): c.mesh = moss_cap(cm.top_radius, p.y)
		elif is_equal_approx(cm.height, 0.14) and is_equal_approx(cm.top_radius, 0.5): c.mesh = bracket(fungi); fungi += 1
		elif is_equal_approx(cm.height, 0.36) and is_equal_approx(cm.top_radius, 0.16): lantern(K, c)
	_branches(K, G)
	_pods(K, G)
	_ropes(K, G)
	_arch(K, G)

# ------------------------------------------------------------------ bark
## a skin round the Y axis: rad(angle, y) at each of ys; normals follow the relief
static func skin(ys: Array, seg: int, rad: Callable, caps := true) -> ArrayMesh:
	var cols := seg + 1; var rows := ys.size()
	var vs := PackedVector3Array(); vs.resize(cols * rows)
	for r in rows:
		for s in seg:
			var a := TAU * s / seg; var R: float = rad.call(a, ys[r])
			vs[r * cols + s] = Vector3(cos(a) * R, ys[r], sin(a) * R)
		vs[r * cols + seg] = vs[r * cols]
	var ns := PackedVector3Array(); ns.resize(cols * rows)
	for r in rows:
		for s in cols:
			var e := vs[r * cols + (s + 1 if s < seg else 1)] - vs[r * cols + (s - 1 if s > 0 else seg - 1)]
			var u := vs[mini(r + 1, rows - 1) * cols + s] - vs[maxi(r - 1, 0) * cols + s]
			ns[r * cols + s] = u.cross(e).normalized()
	var sh := J500.Shapes500.new(); sh._grid("b", vs, ns, cols)
	if caps:
		for r in [0, rows - 1]:
			var cv := PackedVector3Array(); var cn := PackedVector3Array(); var up := Vector3.UP if r > 0 else Vector3.DOWN
			for s in cols: cv.append(Vector3(0, ys[r], 0)); cn.append(up)
			for s in cols: cv.append(vs[r * cols + s]); cn.append(up)
			sh._grid("b", cv, cn, cols)
	return sh.meshes()["b"]

static func _ridge(a: float, y: float, R: float, f: float, stretch: float, off: float) -> float:
	return 1.0 - absf(_nz.get_noise_3d(cos(a) * R * f + off, y * f * stretch, sin(a) * R * f)) * 2.4

## a great trunk: broad flutes that wander as they climb, ridged bark over them, and a flare up into the crown.
## Fine rows where Vesk can see it (above `near`), coarse ones down in the clouds.
static func trunk(rb: float, rt: float, h: float, near: float, off: float) -> ArrayMesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("t549 trunk " + preload("res://scripts/level/load614/load614_mesh.gd").hex([rb, rt, h, near, off]), func() -> Mesh: return _trunk614(rb, rt, h, near, off))
static func _trunk614(rb: float, rt: float, h: float, near: float, off: float) -> ArrayMesh:
	var ys := []; var y := -h / 2.0
	while y < near - 10.0: ys.append(y); y += 2.0
	while y < h / 2.0 - 0.1: ys.append(y); y += 0.26
	ys.append(h / 2.0)
	var top: float = near + 2.2      # the crown deck's underside
	if h / 2.0 > top + 0.6: ys = ys.filter(func(v): return v < top + 0.5); ys.append_array([top + 0.62, h / 2.0 - 0.05, h / 2.0 - 0.015, h / 2.0])
	var sh := J500.Shapes500.new(); var bark := skin(ys, 112, func(a: float, yy: float) -> float:
		var R := lerpf(rb, rt, (yy + h / 2.0) / h)
		var w := _nz.get_noise_2d(yy * 0.13, off) * 1.6
		var fl := pow(absf(sin(a * 2.5 + w + off)), 0.7) - 0.6
		var fl2 := sin(a * 7.0 - w * 2.0 + yy * 0.12)
		var up := smoothstep(top - 2.4, top, yy)
		if yy > top + 0.5: return (1.5 if yy < h / 2.0 - 0.04 else (1.48 if yy < h / 2.0 - 0.01 else 1.44)) + 0.015 * fl2      # the sawn end standing out of the crown's deck, as wide as its collider
		return R * (1.0 + 0.07 * fl + 0.018 * fl2 + 0.2 * up * up * (1.0 + 0.5 * fl)) + 0.05 * (_ridge(a, yy, R, 3.2, 0.16, off) - 0.6), false)
	# its cut face: growth rings
	var arr := bark.surface_get_arrays(0)
	sh.p["b"] = arr[Mesh.ARRAY_VERTEX]; sh.n["b"] = arr[Mesh.ARRAY_NORMAL]; sh.ix["b"] = arr[Mesh.ARRAY_INDEX]
	var vs := PackedVector3Array(); var ns := PackedVector3Array()
	for r in 29:
		var u := 1.0 - r / 28.0; var tilt := 0.35 * cos(r * PI) * (1.0 if r > 0 and r < 28 else 0.0)
		for k in 113:
			var a := TAU * k / 112.0; var e: Vector3 = arr[Mesh.ARRAY_VERTEX][arr[Mesh.ARRAY_VERTEX].size() - 113 + k]
			vs.append(Vector3(e.x * u, h / 2.0, e.z * u)); ns.append(Vector3(cos(a) * tilt, 1.0, sin(a) * tilt).normalized())
	sh._grid("b", vs, ns, 113)
	return sh.meshes()["b"]

static func root_mesh(rb: float, rt: float, h: float, off: float) -> ArrayMesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("t549 root " + preload("res://scripts/level/load614/load614_mesh.gd").hex([rb, rt, h, off]), func() -> Mesh: return _root_mesh614(rb, rt, h, off))
static func _root_mesh614(rb: float, rt: float, h: float, off: float) -> ArrayMesh:
	var ys := []
	for i in 21: ys.append(-h / 2.0 + h * i / 20.0)
	return skin(ys, 28, func(a: float, yy: float) -> float:
		return lerpf(rb, rt, (yy + h / 2.0) / h) * (1.0 + 0.09 * sin(a * 3.0 + yy * 0.35 + off) + 0.04 * sin(a * 7.0 - yy * 0.5)))

## a round of the tree to stand on: rolled rim, bark round the side, tucked in underneath
static func slab(rt: float, rb: float, h: float, off: float) -> ArrayMesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("t549 slab " + preload("res://scripts/level/load614/load614_mesh.gd").hex([rt, rb, h, off]), func() -> Mesh: return _slab614(rt, rb, h, off))
static func _slab614(rt: float, rb: float, h: float, off: float) -> ArrayMesh:
	var ys := []; var prof := {}
	var under := rb * 0.62
	for e in [[-0.5, under], [-0.47, rb * 0.86], [-0.38, rb * 0.97], [-0.2, lerpf(rb, rt, 0.35)], [0.0, lerpf(rb, rt, 0.6)], [0.2, lerpf(rb, rt, 0.85)], [0.36, rt * 1.005], [0.44, rt * 0.995], [0.485, rt * 0.975], [0.5, rt * 0.945]]:
		ys.append(e[0] * h); prof[e[0] * h] = e[1]
	return skin(ys, 96, func(a: float, yy: float) -> float:
		var R: float = prof[yy]
		var k := 1.0 - smoothstep(0.3, 0.5, absf(yy) / h)
		return R + k * (0.03 * sin(a * 5.0 + off) + 0.05 * (_ridge(a, yy, R, 3.0, 0.4, off) - 0.6)))

static func stump(rb: float, rt: float, h: float) -> ArrayMesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("t549 stump " + preload("res://scripts/level/load614/load614_mesh.gd").hex([rb, rt, h]), func() -> Mesh: return _stump614(rb, rt, h))
static func _stump614(rb: float, rt: float, h: float) -> ArrayMesh:
	var ys := []
	for i in 13: ys.append(-h / 2.0 + (h - 0.03) * i / 12.0)
	ys.append(h / 2.0)
	return skin(ys, 56, func(a: float, yy: float) -> float:
		var u := (yy + h / 2.0) / h
		var flare := pow(1.0 - u, 3.0)
		var R := lerpf(rb, rt, u) * (1.0 + flare * (0.16 + 0.16 * sin(a * 5.0 + 0.7))) - (0.025 if u > 0.985 else 0.0)
		return R + 0.035 * (_ridge(a, yy, R, 4.0, 0.25, 2.0) - 0.6))

## a limb along a curve, its thickness changing from end to end, with ridges running its length
static func limb(sh: J500.Shapes500, m: String, pts: Array, rs: Array, seg := 20, rough := 0.06) -> void:
	var c := Curve3D.new(); c.bake_interval = 0.12
	for i in pts.size():
		var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - pts[maxi(i - 1, 0)]) / 6.0
		c.add_point(pts[i], -t, t)
	var bp := c.get_baked_points(); var n := bp.size()
	var side := Vector3.UP if absf((bp[1] - bp[0]).normalized().y) < 0.8 else Vector3.RIGHT
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var cols := seg + 1
	for i in n:
		var t := (bp[mini(i + 1, n - 1)] - bp[maxi(i - 1, 0)]).normalized()
		side = (side - t * side.dot(t)).normalized(); var o := t.cross(side)
		var u := float(i) / (n - 1) * (rs.size() - 1); var k := mini(int(u), rs.size() - 2)
		var R := lerpf(rs[k], rs[k + 1], smoothstep(0.0, 1.0, u - k))
		for s in cols:
			var a := TAU * s / seg
			var q := R * (1.0 + rough * sin(a * 3.0 + i * 0.11) + rough * 0.6 * sin(a * 8.0 - i * 0.07))
			vs.append(bp[i] + (side * cos(a) + o * sin(a)) * q)
	for i in n:
		for s in cols:
			var e := vs[i * cols + (s + 1 if s < seg else 1)] - vs[i * cols + (s - 1 if s > 0 else seg - 1)]
			var l := vs[mini(i + 1, n - 1) * cols + s] - vs[maxi(i - 1, 0) * cols + s]
			var nn := e.cross(l).normalized()
			ns.append(nn if nn.dot(vs[i * cols + s] - bp[i]) > 0.0 else -nn)
	sh._grid(m, vs, ns, cols)

## the limb under each branch pad: out of the trunk with a thick collar, then three fingers spread under the pad
static func _branches(K, G) -> void:
	var T := Vector3(G.TREE.x, 0, G.TREE.y)
	for i in G.PAD_TOP.size():
		var p: Vector3 = G.pad_pos(i)
		var mid: Vector3 = (T + Vector3(0, p.y - 1.6, 0) + p - Vector3(0, 0.55, 0)) / 2.0
		for c in K.root.get_children():
			if not (c is MeshInstance3D and c.mesh == K._trunk and c.position.is_equal_approx(mid)): continue
			var out := (Vector3(p.x, 0, p.z) - T).normalized(); var side := out.cross(Vector3.UP)
			var from := T + Vector3(0, p.y - 2.0, 0) + out * 1.0 - mid
			var to := p - Vector3(0, 0.95, 0) - out * 0.35 - mid
			var sh := J500.Shapes500.new()
			limb(sh, "b", [from - Vector3(0, 0.5, 0), from + out * 0.75 + Vector3(0, 0.12, 0), lerp(from, to, 0.55) + Vector3(0, 0.02, 0) + side * 0.12, to], [0.62, 0.42, 0.32, 0.29, 0.27], 24)
			for f in [[0.9, 0.35], [-0.85, 0.45], [0.05, 1.05]]:
				var tip: Vector3 = p - Vector3(0, 0.42, 0) + side * f[0] + out * (f[1] - 0.35) - mid
				limb(sh, "b", [to - out * 0.25, lerp(to, tip, 0.45) - Vector3(0, 0.05, 0), tip], [0.24, 0.17, 0.11], 16)
			c.mesh = sh.meshes()["b"]; c.transform = Transform3D(Basis.IDENTITY, mid)

# ------------------------------------------------------------------ on the trees
## moss on a branch pad: flat to stand on, rolled over the rim and hanging in uneven tongues
static func moss_cap(R: float, off: float) -> ArrayMesh:
	var sh := J500.Shapes500.new(); var seg := 96; var cols := seg + 1
	var vs := PackedVector3Array(); var ns := PackedVector3Array()
	for st in [[0.0, 0.01, 0.0], [0.6, 0.01, 0.0], [0.93, 0.01, 0.15], [0.99, 0.0, 0.7], [1.035, -0.035, 1.25], [1.045, -0.4, 1.55], [1.02, -1.0, 1.6]]:
		for s in cols:
			var a := TAU * s / seg
			var drip := 0.07 + 0.09 * pow(absf(sin(a * 6.5 + off)), 2.0) + 0.05 * absf(sin(a * 11.0 + off * 2.0))
			var y: float = st[1] if st[1] > -0.1 else -0.035 + st[1] * drip
			vs.append(Vector3(cos(a) * R * st[0], y, sin(a) * R * st[0]))
			ns.append(Vector3(cos(a) * sin(st[2]), cos(st[2]), sin(a) * sin(st[2])).normalized())
	sh._grid("m", vs, ns, cols)
	return sh.meshes()["m"]

## a shelf fungus: a wavy fan with growth ridges on top and a soft hollow underneath
static func bracket(i: int) -> ArrayMesh:
	var sh := J500.Shapes500.new(); var seg := 48; var cols := seg + 1; var ys := []
	for side in 2:
		var vs := PackedVector3Array(); var ns := PackedVector3Array(); var rings := 14
		for r in rings + 1:
			var u := float(r) / rings
			for s in cols:
				var a := TAU * s / seg
				var R := 0.5 * (1.0 + 0.07 * sin(a * 5.0 + i) + 0.035 * sin(a * 9.0 + i * 2.0))
				var wave := 0.025 * u * u * sin(a * 7.0 + i)
				var y := 0.07 * sqrt(maxf(1.0 - pow(u, 3.0), 0.0)) + 0.009 * sin(u * 26.0) * (1.0 - u) + wave if side == 0 else -0.075 * pow(maxf(1.0 - u * u, 0.0), 0.7) + wave
				vs.append(Vector3(cos(a) * R * u, y, sin(a) * R * u))
		for r in rings + 1:
			for s in cols:
				var e := vs[r * cols + (s + 1 if s < seg else 1)] - vs[r * cols + (s - 1 if s > 0 else seg - 1)]
				var l := vs[mini(r + 1, rings) * cols + s] - vs[maxi(r - 1, 0) * cols + s]
				var nn := e.cross(l).normalized(); var up := 1.0 if side == 0 else -1.0
				if nn.length_squared() < 0.5: nn = Vector3(0, up, 0)
				ns.append(nn if nn.y * up >= 0.0 else -nn)
		sh._grid("f", vs, ns, cols)
	return sh.meshes()["f"]

## the glowing pods under the pads hung from nothing: a seed pod with a cap of sepals on a stem up into the pad
static func _pods(K, G) -> void:
	for i in G.PAD_TOP.size():
		var at: Vector3 = G.pad_pos(i) + Vector3(0.6, -1.3, 0.4)
		for c in K.root.get_children():
			if not (c is MeshInstance3D and c.mesh is SphereMesh and c.position.is_equal_approx(at)): continue
			var s := P532.Kit532.new()
			s.turn("glow", [[0.0, -0.27], [0.05, -0.245], [0.12, -0.19], [0.185, -0.1], [0.215, 0.0], [0.2, 0.09], [0.15, 0.17], [0.08, 0.225], [0.0, 0.24]], Transform3D.IDENTITY, 28)
			limb(s, "stem", [Vector3(0, 0.2, 0), Vector3(0.03, 0.45, 0.02), Vector3(-0.02, 0.75, -0.01), Vector3(0.0, 1.0, 0.0)], [0.05, 0.022, 0.02, 0.045], 10)
			s.turn("stem", [[0.17, 0.13], [0.165, 0.17], [0.11, 0.22], [0.05, 0.25], [0.0, 0.255]], Transform3D.IDENTITY, 24)
			for k in 5:
				var a := TAU * k / 5.0; var d := Vector3(cos(a), 0, sin(a))
				limb(s, "stem", [d * 0.13 + Vector3(0, 0.19, 0), d * 0.2 + Vector3(0, 0.1, 0), d * 0.235 + Vector3(0, -0.02, 0), d * 0.27 + Vector3(0, -0.1, 0)], [0.035, 0.028, 0.004], 8, 0.0)
			var ms := s.meshes(); c.mesh = ms["glow"]
			K.mesh(ms["stem"], K.bark_mat, Vector3.ZERO, c)

## the lanterns under the crown: a glowing glass barrel in a brass cage
static func lantern(K, c: MeshInstance3D) -> void:
	var s := P532.Kit532.new()
	s.turn("glow", [[0.0, -0.18], [0.1, -0.18], [0.135, -0.14], [0.155, -0.06], [0.158, 0.02], [0.145, 0.1], [0.115, 0.16], [0.09, 0.18], [0.0, 0.18]], Transform3D.IDENTITY, 28)
	s.turn("brass", [[0.0, 0.17], [0.15, 0.165], [0.158, 0.18], [0.13, 0.205], [0.07, 0.235], [0.035, 0.27], [0.03, 0.29], [0.0, 0.295]], Transform3D.IDENTITY, 28)
	s.turn("brass", [[0.0, -0.245], [0.02, -0.24], [0.028, -0.222], [0.02, -0.205], [0.06, -0.2], [0.13, -0.19], [0.135, -0.17], [0.0, -0.165]], Transform3D.IDENTITY, 28)
	for k in 6:
		var a := TAU * k / 6.0; var d := Vector3(cos(a), 0, sin(a))
		s.tube("brass", [d * 0.125 + Vector3(0, -0.18, 0), d * 0.166 + Vector3(0, -0.06, 0), d * 0.169 + Vector3(0, 0.02, 0), d * 0.14 + Vector3(0, 0.17, 0)], 0.007, 6)
	var ms := s.meshes(); c.mesh = ms["glow"]
	var b: MeshInstance3D = K.mesh(ms["brass"], K.brass_mat, Vector3.ZERO, c); b.name = "T549_cage"

static func thread(h: float) -> ArrayMesh:
	var s := P532.Kit532.new()
	s.tube("t", [Vector3(0, -h / 2.0 + 0.14, 0), Vector3(0, 0, 0), Vector3(0, h / 2.0, 0)], 0.011, 8)
	var ring := []
	for k in 13: ring.append(Vector3(cos(TAU * k / 12.0) * 0.035, -h / 2.0 + 0.13 + sin(TAU * k / 12.0) * 0.035, 0))
	s.tube("t", ring, 0.008, 6)
	return s.meshes()["t"]

# ------------------------------------------------------------------ decks and bridge
## a round deck of boards with a groove between each, in place of a flat disc
static func boards(c: MeshInstance3D, R: float) -> void:
	var s := J500.Shapes500.new(); var w := 0.27; var g := 0.011; var top := 0.01; var n := int(R / w) + 1
	var lie := Basis(Vector3.RIGHT, PI / 2)      # the wood shader's grain runs up a mesh's own Y
	for i in range(-n, n + 1):
		var x0 := (i - 0.5) * w; var x1 := x0 + w
		var xs := [x0 + g * 0.3, x0 + g, lerpf(x0, x1, 0.33), lerpf(x0, x1, 0.67), x1 - g, x1 - g * 0.3]
		if maxf(absf(x0), absf(x1)) > R - 0.02:
			if minf(absf(x0), absf(x1)) > R - 0.06: continue
			for k in xs.size(): xs[k] = clampf(xs[k], -R + 0.02, R - 0.02)
		var joint := (fposmod(i * 0.37, 1.0) - 0.5) * R
		for half in 2:
			var vs := PackedVector3Array(); var ns := PackedVector3Array()
			for e in 2:
				for k in 6:
					var z := sqrt(maxf(R * R - xs[k] * xs[k], 0.0))
					var zz := (-z if e == 0 else minf(joint - 0.004, z)) if half == 0 else (maxf(joint + 0.004, -z) if e == 0 else z)
					vs.append(lie.inverse() * Vector3(xs[k], top - (0.016 if k == 0 or k == 5 else 0.0), zz))
					ns.append(lie.inverse() * (Vector3.UP if k > 0 and k < 5 else Vector3(-0.7 if k == 0 else 0.7, 0.7, 0)))
			s._grid("w", vs, ns, 6)
	c.mesh = s.meshes()["w"]; c.basis = lie

static func rope_post(h: float) -> ArrayMesh:
	var ys := []
	for i in 11: ys.append(-h / 2.0 + (h - 0.03) * i / 10.0)
	ys.append(h / 2.0 - 0.012); ys.append(h / 2.0)
	return skin(ys, 20, func(a: float, yy: float) -> float:
		var u := (yy + h / 2.0) / h
		return lerpf(0.075, 0.064, u) * (1.0 + 0.05 * sin(a * 3.0 + yy * 4.0) + 0.025 * sin(a * 7.0)) * (0.72 if u > 0.995 else (0.93 if u > 0.98 else 1.0)))

static func brass_post(h: float) -> ArrayMesh:
	var s := P532.Kit532.new(); var b := -h / 2.0
	s.turn("b", [[0.17, b], [0.17, b + 0.02], [0.15, b + 0.035], [0.115, b + 0.05], [0.1, b + 0.1], [0.088, b + 0.16], [0.082, h / 2.0 - 0.2], [0.1, h / 2.0 - 0.185], [0.108, h / 2.0 - 0.165], [0.1, h / 2.0 - 0.145], [0.075, h / 2.0 - 0.13], [0.07, h / 2.0 - 0.11], [0.1, h / 2.0 - 0.075], [0.108, h / 2.0 - 0.04], [0.095, h / 2.0], [0.06, h / 2.0 + 0.03], [0.0, h / 2.0 + 0.042]], Transform3D.IDENTITY, 28)
	return s.meshes()["b"]

## a laid rope: three strands twisting round each other
static func rope(s: J500.Shapes500, m: String, pts: PackedVector3Array, r: float) -> void:
	var seg := 12; var vs := PackedVector3Array(); var ns := PackedVector3Array(); var n := pts.size(); var run := 0.0
	for i in n:
		var t := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var sd := t.cross(Vector3.UP).normalized(); var o := sd.cross(t)
		if i > 0: run += pts[i].distance_to(pts[i - 1])
		for k in seg + 1:
			var a := TAU * k / seg; var ph := a * 3.0 - run / (r * 7.0) * TAU
			var d := sd * cos(a) + o * sin(a); var tang := -sd * sin(a) + o * cos(a)
			vs.append(pts[i] + d * r * (0.86 + 0.16 * absf(cos(ph * 0.5))))
			ns.append((d + tang * signf(cos(ph * 0.5)) * sin(ph * 0.5) * 0.45).normalized())
	s._grid(m, vs, ns, seg + 1)

## the bridge: laid hand ropes with a lashing at each post, and two bearing ropes under the planks that carry them
static func _ropes(K, G) -> void:
	var b = K._batches.get("rope")
	if b == null: return
	var keep := []      # the bunting's cords share this batch
	for x in b.xf:
		if absf(x.origin.x - (G.TREE.x - 0.2)) > 1.0 or x.origin.y < G.CROWN_Y or x.origin.z > G.TREE.y: keep.append(x)
	if b.xf.size() - keep.size() != 20: push_warning("tree549: hand ropes not found"); return
	b.xf = keep; b.col = b.col.slice(0, keep.size())
	var z0: float = G.TREE.y - G.CROWN_R + 0.3; var z1: float = G.LOOK.z + G.LOOK_R - 0.3
	var mid := Vector3(G.TREE.x - 0.2, G.CROWN_Y, (z0 + z1) / 2.0)
	for sx in [-1.0, 1.0]:
		var s := J500.Shapes500.new(); var n := int(absf(z1 - z0) / 0.045)
		var hand := PackedVector3Array(); var bear := PackedVector3Array()
		for i in n + 1:
			var u := float(i) / n; var z := lerpf(z0, z1, u) - mid.z; var sag := sin(u * PI)
			hand.append(Vector3(0, 1.05 - sag * 0.25, z)); bear.append(Vector3(-sx * 0.25, -0.122 - sag * 0.12, z))
		rope(s, "r", hand, 0.03); rope(s, "r", bear, 0.028); var laid := [[hand, 0.03, false], [bear, 0.028, false]]
		for k in 5:
			var u := k / 4.0; var y := 1.05 - sin(u * PI) * 0.25; var z := lerpf(z0, z1, u) - mid.z; var coil := PackedVector3Array()
			for i in 73: coil.append(Vector3(cos(TAU * i / 18.0) * 0.082, y - 0.055 + i / 72.0 * 0.11, z + sin(TAU * i / 18.0) * 0.082))
			rope(s, "r", coil, 0.016); laid.append([coil, 0.016, true])
		var mi: MeshInstance3D = K.mesh(O895.ropes(s.meshes()["r"], laid), b.mat, mid + Vector3(sx * 0.95, 0, 0)); mi.name = "T549_rope"; O895.own(mi)

# ------------------------------------------------------------------ dome and arch
static func _dome(K, holder: Node3D, G) -> void:
	var r: float = G.DOME_R; var wall := 1.4
	var rib = K._batches.get("rib")
	if rib == null: return
	K._batches.erase("rib")
	# one rib: a T-section, flat flange outside and a web inside, up the wall and over to the crown ring
	var s := J500.Shapes500.new(); var path := [[Vector2(r, 0), Vector2(1, 0)], [Vector2(r, wall), Vector2(1, 0)]]
	for i in range(1, 33):
		var t := i / 32.0 * (PI / 2 - 0.045); path.append([Vector2(cos(t) * r, wall + sin(t) * r), Vector2(cos(t), sin(t))])
	var prof := [[-0.066, 0.03], [-0.06, 0.05], [0.06, 0.05], [0.066, 0.03], [0.06, 0.012], [0.018, 0.006], [0.014, -0.075], [-0.014, -0.075], [-0.018, 0.006], [-0.06, 0.012], [-0.066, 0.03]]
	for e in prof.size() - 1:
		var a: Array = prof[e]; var b: Array = prof[e + 1]; var d := Vector2(b[0] - a[0], b[1] - a[1]).normalized(); var nn := Vector2(-d.y, d.x)
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for q in path:
			var P: Vector2 = q[0]; var N: Vector2 = q[1]
			for c in [a, b]:
				vs.append(Vector3(c[0], P.y + N.y * c[1], P.x + N.x * c[1])); ns.append(Vector3(nn.x, N.y * nn.y, N.x * nn.y))
		s._grid("rib", vs, ns, 2)
	s.box("rib", Vector3(0, 0.33, r), Vector3(0.2, 0.06, 0.17), 0.015)      # its foot on the kerb
	for sx in [-1.0, 1.0]:
		s.turn("rib", [[0.02, 0.36], [0.018, 0.375], [0.0, 0.38]], Transform3D(Basis.IDENTITY, Vector3(sx * 0.078, 0.0, r + 0.05)), 8)
	for lat in [0.35, 0.75]:      # cleats where the rings cross
		var N := Vector3(0, sin(lat), cos(lat)); var side := Vector3.RIGHT
		var xf := Transform3D(Basis(side, N, side.cross(N)), Vector3(0, wall, 0) + N * (r + 0.05))
		s.turn("rib", [[0.05, 0.0], [0.05, 0.012], [0.04, 0.02], [0.02, 0.024], [0.018, 0.036], [0.0, 0.04]], xf, 16)
	var m: Mesh = s.meshes()["rib"]
	for k in 12: K.add_inst("rib", m, K.frame_mat, Transform3D(Basis(Vector3.UP, k * TAU / 12.0), G.DOME))
	for c in holder.get_children():
		if not (c is MeshInstance3D): continue
		if c.mesh is TorusMesh: c.mesh.rings = 96; c.mesh.ring_segments = 14
		elif c.mesh is SphereMesh and c.mesh.is_hemisphere:
			c.mesh.radial_segments = 72; c.mesh.rings = 20
			if G1032.on(): c.mesh = G1032.open_dome(c.mesh)      # g1032: without the sheet of glass across its foot
		elif c.mesh is SphereMesh: c.mesh.radial_segments = 32; c.mesh.rings = 16
		elif c.mesh is BoxMesh and c.material_override == K.frame_mat: c.mesh = _lintel(c.mesh.size)
		elif c.mesh is CylinderMesh and is_equal_approx(c.mesh.height, wall) and is_equal_approx(c.mesh.top_radius, r): c.mesh.radial_segments = 72
		elif c.mesh is CylinderMesh and is_equal_approx(c.mesh.height, 2.8): c.mesh = _door_post()
		elif c.mesh is CylinderMesh and is_equal_approx(c.mesh.height, 0.6): c.mesh = _finial()

static func _lintel(size: Vector3) -> ArrayMesh:
	var s := J500.Shapes500.new()
	s.box("l", Vector3(0, -0.02, 0), Vector3(size.x - 0.06, 0.17, 0.22), 0.012)
	s.box("l", Vector3(0, 0.095, 0), Vector3(size.x, 0.06, size.z), 0.02)
	s.box("l", Vector3(0, 0.05, 0), Vector3(size.x - 0.03, 0.04, 0.26), 0.015)
	s.box("l", Vector3(0, -0.11, 0), Vector3(size.x - 0.04, 0.03, 0.25), 0.012)
	return s.meshes()["l"]

static func _door_post() -> ArrayMesh:
	var s := P532.Kit532.new()
	s.turn("p", [[0.21, -1.4], [0.21, -1.34], [0.19, -1.31], [0.17, -1.29], [0.155, -1.22], [0.165, -1.18], [0.15, -1.15], [0.142, -1.0], [0.122, 1.12], [0.14, 1.14], [0.148, 1.17], [0.14, 1.2], [0.122, 1.22], [0.12, 1.26], [0.15, 1.31], [0.165, 1.34], [0.165, 1.4], [0.0, 1.4]], Transform3D.IDENTITY, 32)
	return s.meshes()["p"]

static func _finial() -> ArrayMesh:
	var s := P532.Kit532.new()
	s.turn("f", ([[0.0, -0.33]] if preload("res://scripts/level/g932/g932.gd").ON else []) + [[0.34, -0.33], [0.33, -0.27], [0.26, -0.22], [0.16, -0.18], [0.11, -0.1], [0.15, -0.06], [0.165, -0.02], [0.15, 0.02], [0.09, 0.06], [0.075, 0.12], [0.11, 0.19], [0.17, 0.24], [0.18, 0.27], [0.0, 0.28]], Transform3D.IDENTITY, 32)      # g932: closed below, you look up at it from inside the dome
	return s.meshes()["f"]

## the entrance arch: posts with a base and collars, a moulded beam with ball ends. The board and its letters are left alone.
static func _arch(K, G) -> void:
	for c in K.root.get_children():
		if not (c is MeshInstance3D) or absf(c.position.z + 13.75) > 0.01: continue
		if c.mesh is CylinderMesh and is_equal_approx(c.mesh.height, 5.2):
			var s := P532.Kit532.new()
			s.turn("p", [[0.27, -2.6], [0.27, -2.5], [0.24, -2.45], [0.2, -2.42], [0.19, -2.2], [0.215, -2.17], [0.215, -2.13], [0.185, -2.1], [0.172, -1.9], [0.15, 1.3], [0.175, 1.32], [0.18, 1.36], [0.175, 1.4], [0.148, 1.42], [0.142, 2.42], [0.18, 2.47], [0.2, 2.5], [0.2, 2.6]], Transform3D.IDENTITY, 28)
			c.mesh = s.meshes()["p"]
		elif c.mesh is CylinderMesh and is_equal_approx(c.mesh.height, 0.2):
			var s := P532.Kit532.new()
			s.turn("c", [[0.0, -0.1], [0.23, -0.1], [0.24, -0.07], [0.23, -0.04], [0.16, 0.0], [0.09, 0.03], [0.08, 0.06], [0.12, 0.1], [0.15, 0.16], [0.155, 0.21], [0.14, 0.27], [0.09, 0.32], [0.0, 0.345]], Transform3D.IDENTITY, 28)
			c.mesh = s.meshes()["c"]
		elif c.mesh is BoxMesh and is_equal_approx(c.mesh.size.y, 0.22):
			var s := J500.Shapes500.new(); var w: float = c.mesh.size.x
			s.box("b", Vector3(0, 0.0, 0), Vector3(w, 0.12, 0.15), 0.012)
			s.box("b", Vector3(0, 0.085, 0), Vector3(w, 0.05, 0.22), 0.016)
			s.box("b", Vector3(0, -0.085, 0), Vector3(w, 0.05, 0.22), 0.016)
			c.mesh = s.meshes()["b"]
