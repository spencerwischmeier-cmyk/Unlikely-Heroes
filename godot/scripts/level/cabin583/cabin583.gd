extends RefCounted
## cabin583: the cabins and hand props of the Crane Yard, the docks and the mast hold up close (PC tier only; `--no-cabin583`
## = as before). Road barriers were stepped slabs, the tool cart a box on ten-sided discs, the two container cabins had
## square bars for struts and rails and stairs hanging in the air, lamp posts and aerials had eight sides. Same outer
## sizes, places, materials and marks; windows (front503), cloth nets (life144) and sign boards are left alone.
## The kit loader (routes_look.gd) calls dress() once per model.
const T := preload("res://scripts/level/tall532/tall532.gd")
const V := preload("res://scripts/level/volt558/volt558.gd")
const Device := preload("res://scripts/device.gd")
const SIDE := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))       # a lathe's y runs along +x
const FRONT := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))      # a lathe's y runs out along +z

static var ON := not OS.get_cmdline_user_args().has("--no-cabin583")

static func dress(path: String, mesh: Mesh) -> Mesh:
	if not ON or mesh == null or Device.tier() != "pc" or Device.lite(): return mesh
	var make: Callable
	match path.get_file().get_basename():
		"yd_barrier": make = _barrier
		"yd_tool_cart": make = _cart
		"yd_canteen": make = _canteen
		"yd_site_office": make = _office
		"dk_net_rack": make = _rack
		"dk_lantern": make = _lantern
		"ms_kiosk": make = _kiosk
		"ms_yagi": make = _yagi
		_: return mesh
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("cabin583 " + path, func() -> Mesh: var b := T.Build.new(mesh); make.call(b); return b.done(), preload("res://scripts/level/load614/load614_mesh.gd").mats(mesh))   # load614: kept on disk

static func _at(x: float, y: float, z: float, turn := Basis.IDENTITY) -> Transform3D: return Transform3D(turn, Vector3(x, y, z))

## a road barrier: wide foot, sloped shoulder, slim wall, a gap between the blocks
static func _barrier(b: T.Build) -> void:
	const RED := 0; const WHITE := 1; const LAMP := 2
	for s in 3: b.clear(s)
	const HALF := [Vector2(0.27, 0.0), Vector2(0.3, 0.025), Vector2(0.3, 0.13), Vector2(0.285, 0.155), Vector2(0.155, 0.31), Vector2(0.13, 0.36), Vector2(0.11, 0.74), Vector2(0.095, 0.775)]
	for i in 4:
		var x0 := -1.0 + i * 0.5
		_bar(b, RED if i % 2 == 0 else WHITE, HALF, x0 + 0.004, x0 + 0.496, 0.012)
	_bar(b, WHITE, [Vector2(0.1, 0.77), Vector2(0.12, 0.782), Vector2(0.12, 0.812), Vector2(0.105, 0.828), Vector2(0.09, 0.83)], -1.0, 1.0, 0.01)
	b.lathe(WHITE, [Vector2(0.066, 0.83), Vector2(0.066, 0.842), Vector2(0.056, 0.848)], 20, _at(0.9, 0, 0))
	V._turned(b, LAMP, [Vector2(0.054, 0.845), Vector2(0.056, 0.87), Vector2(0.05, 0.895), Vector2(0.03, 0.914), Vector2(0.0, 0.92)], 20, _at(0.9, 0, 0))

## a bar along x with a half outline [z, y] mirrored in z, its ends chamfered
static func _bar(b: T.Build, s: int, half: Array, x0: float, x1: float, bevel: float) -> void:
	var line: Array = half.duplicate()
	for i in half.size(): line.append(Vector2(-(half[-1 - i] as Vector2).x, (half[-1 - i] as Vector2).y))
	var mid := Vector2.ZERO
	for p: Vector2 in half: mid.y += p.y / half.size()
	var at := func(p: Vector2, x: float, k: float) -> Vector3:
		var q := mid + (p - mid) * (1.0 - k / maxf((p - mid).length(), 0.001)); return Vector3(x, q.y, q.x)
	for i in line.size() - 1:
		var p: Vector2 = line[i]; var q: Vector2 = line[i + 1]; var d := q - p
		var nr := Vector3(0, -d.x, d.y).normalized()
		if nr.dot(Vector3(0, (p.y + q.y) * 0.5 - mid.y, (p.x + q.x) * 0.5)) < 0.0: nr = -nr
		b.quad(s, at.call(p, x0 + bevel, 0.0), at.call(p, x1 - bevel, 0.0), at.call(q, x1 - bevel, 0.0), at.call(q, x0 + bevel, 0.0), nr)
		for e: Array in [[x0, 1.0], [x1, -1.0]]:
			b.quad(s, at.call(p, e[0] + e[1] * bevel, 0.0), at.call(p, e[0], bevel), at.call(q, e[0], bevel), at.call(q, e[0] + e[1] * bevel, 0.0), (nr - Vector3(e[1], 0, 0)).normalized())
	for i in half.size() - 1:
		var p: Vector2 = half[i]; var q: Vector2 = half[i + 1]
		for e: Array in [[x0, -1.0], [x1, 1.0]]:
			b.quad(s, at.call(p, e[0], bevel), at.call(q, e[0], bevel), at.call(Vector2(-q.x, q.y), e[0], bevel), at.call(Vector2(-p.x, p.y), e[0], bevel), Vector3(e[1], 0, 0))

static func _cart(b: T.Build) -> void:
	const RED := 0; const DRAWER := 1; const STEEL := 2; const RUBBER := 3; const DARK := 4; const CAN := 5
	for s in [STEEL, RUBBER, DARK, CAN]: b.clear(s)
	b.box(STEEL, Vector3(0, 1.012, 0), Vector3(1.3, 0.014, 0.7))                                     # a tray top with a rolled lip
	b.box(RUBBER, Vector3(0, 1.024, 0), Vector3(1.24, 0.012, 0.64))
	for z: float in [-0.342, 0.342]: b.box(STEEL, Vector3(0, 1.03, z), Vector3(1.3, 0.05, 0.016))
	for x: float in [-0.642, 0.642]: b.box(STEEL, Vector3(x, 1.03, 0), Vector3(0.016, 0.05, 0.668))
	for i in 3: _spanner(b, STEEL, _at(-0.375 + i * 0.15, 1.037, 0.0, Basis(Vector3.UP, 0.12)), 0.18 - i * 0.02)
	for i in 4:
		var y := 0.375 + i * 0.18
		V._tube(b, STEEL, V._smooth([Vector3(-0.15, y, 0.322), Vector3(-0.145, y, 0.342), Vector3(-0.12, y, 0.35), Vector3(0.12, y, 0.35), Vector3(0.145, y, 0.342), Vector3(0.15, y, 0.322)], 3), 0.009, 8)
		b.lathe(STEEL, [Vector2(0.014, 0.0), Vector2(0.014, 0.006), Vector2(0.0, 0.006)], 14, _at(0.46, y - 0.01, 0.325, FRONT))
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.24, 0.24]:                                                           # casters: a forked plate, a tyre and a hub
			V._turned(b, RUBBER, [Vector2(0.052, -0.02), Vector2(0.08, -0.022), Vector2(0.088, -0.014), Vector2(0.09, 0.0), Vector2(0.088, 0.014), Vector2(0.08, 0.022), Vector2(0.052, 0.02)], 24, _at(x, 0.09, z, FRONT))
			b.lathe(STEEL, [Vector2(0.0, -0.03), Vector2(0.018, -0.03), Vector2(0.018, -0.016), Vector2(0.055, -0.014), Vector2(0.055, 0.014), Vector2(0.018, 0.016), Vector2(0.018, 0.03), Vector2(0.0, 0.03)], 20, _at(x, 0.09, z, FRONT))
			for k: float in [-0.029, 0.029]: b.box(DARK, Vector3(x, 0.14, z + k), Vector3(0.05, 0.13, 0.006))
			b.box(DARK, Vector3(x, 0.203, z), Vector3(0.1, 0.012, 0.085))
	for x: float in [-0.603, 0.603]:                                                                # pressed ribs on the ends, corner guards
		for y: float in [0.4, 0.62, 0.84]: b.box(RED, Vector3(x, y, 0), Vector3(0.014, 0.05, 0.44))
		for z: float in [-0.303, 0.303]: b.box(DARK, Vector3(x, 0.235, z), Vector3(0.03, 0.07, 0.03))
	V._tube(b, DARK, V._smooth([Vector3(-0.64, 1.0, -0.23), Vector3(-0.76, 1.055, -0.235), Vector3(-0.84, 1.09, -0.225), Vector3(-0.85, 1.1, -0.18), Vector3(-0.85, 1.1, 0.18), Vector3(-0.84, 1.09, 0.225), Vector3(-0.76, 1.055, 0.235), Vector3(-0.64, 1.0, 0.23)], 4), 0.018, 12)
	b.box(DARK, Vector3(0.4, 1.1, -0.1), Vector3(0.25, 0.1, 0.18)); b.box(DARK, Vector3(0.4, 1.167, -0.1), Vector3(0.256, 0.028, 0.186))   # a tool box, a tin with two screwdrivers
	V._tube(b, STEEL, V._smooth([Vector3(0.33, 1.18, -0.1), Vector3(0.335, 1.205, -0.1), Vector3(0.36, 1.212, -0.1), Vector3(0.44, 1.212, -0.1), Vector3(0.465, 1.205, -0.1), Vector3(0.47, 1.18, -0.1)], 3), 0.008, 8)
	for x: float in [0.33, 0.47]: b.box(STEEL, Vector3(x, 1.15, -0.006), Vector3(0.022, 0.05, 0.008))
	b.lathe(CAN, [Vector2(0.076, 1.032), Vector2(0.079, 1.036), Vector2(0.079, 1.044), Vector2(0.076, 1.048), Vector2(0.076, 1.236), Vector2(0.08, 1.24), Vector2(0.08, 1.25), Vector2(0.072, 1.25), Vector2(0.071, 1.1), Vector2(0.0, 1.1)], 24, _at(0.2, 0, 0.15))
	for d: Array in [[Vector3(0.17, 1.1, 0.15), Vector3(0.3, 1.35, 0.15)], [Vector3(0.21, 1.1, 0.18), Vector3(0.17, 1.31, 0.11)]]:
		var u: Vector3 = (d[1] - d[0]).normalized()
		V._tube(b, STEEL, [d[0], d[1]], 0.005, 6); V._tube(b, DARK, [d[1] - u * 0.07, d[1]], 0.013, 10); V._ball(b, DARK, d[1], 0.013)

static func _spanner(b: T.Build, s: int, f: Transform3D, h: float) -> void:
	b.box(s, f.origin, Vector3(0.02, 0.01, h * 2.0 - 0.05), f.basis)
	var ring: Array = []
	for i in 13: ring.append(f * Vector3(cos(i * TAU / 12.0) * 0.02, 0, sin(i * TAU / 12.0) * 0.02 + h - 0.005))
	V._tube(b, s, ring, 0.008, 6)
	for k: float in [-1.0, 1.0]: b.box(s, f * Vector3(k * 0.016, 0, -h + 0.008), Vector3(0.012, 0.012, 0.04), f.basis * Basis(Vector3.UP, -k * 0.35))

## what every container gets: edge rails, ribs on the roof and the far end, doors with locking bars on the near end
static func _box(b: T.Build, paint: int, iron: int, at: Vector3) -> void:
	for y: float in [0.05, 2.55]:
		for z: float in [-1.215, 1.215]: b.box(paint, at + Vector3(0, y, z), Vector3(5.7, 0.1, 0.05))
		for x: float in [-3.012, 3.012]: b.box(paint, at + Vector3(x, y, 0), Vector3(0.045, 0.1, 2.1))
	for i in 7: b.box(paint, at + Vector3(-2.55 + i * 0.85, 2.606, 0), Vector3(0.16, 0.024, 2.2))
	for i in 6: b.box(paint, at + Vector3(3.008, 1.3, -0.95 + i * 0.38), Vector3(0.035, 2.35, 0.13))
	for z: float in [-0.56, 0.56]:
		b.box(paint, at + Vector3(-3.008, 1.3, z), Vector3(0.036, 2.3, 1.04))
		for k: float in [-0.3, 0.12]:
			var zz := z * 1.0 + k * signf(z)
			V._tube(b, iron, [at + Vector3(-3.045, 0.12, zz), at + Vector3(-3.045, 2.48, zz)], 0.018, 8)
			for y: float in [0.25, 1.3, 2.35]: b.box(iron, at + Vector3(-3.04, y, zz), Vector3(0.03, 0.05, 0.08))
		b.box(iron, at + Vector3(-3.062, 1.05, z - 0.09 * signf(z)), Vector3(0.018, 0.03, 0.4))
		for y: float in [0.45, 1.3, 2.15]: b.box(iron, at + Vector3(-3.03, y, signf(z) * 1.1), Vector3(0.03, 0.12, 0.06))

static func _canteen(b: T.Build) -> void:
	const PAINT := 0; const IRON := 1; const WOOD := 3; const CREAM := 8; const RED := 9; const PIPE := 12
	b.keep(IRON, func(p: Vector3) -> bool: return absf(p.x) > 2.0)
	_box(b, PAINT, IRON, Vector3.ZERO)
	for x: float in [-1.5, 1.5]:                                                                    # gas struts hold the flap up
		var p := Vector3(x, 0.96, 1.25); var q := Vector3(x, 2.17, 2.25); var m := p.lerp(q, 0.55)
		V._tube(b, IRON, [p, m], 0.024, 12); V._tube(b, PIPE, [m, q], 0.013, 10)
		for e: Vector3 in [p, q]: V._tube(b, IRON, [e - Vector3(0.03, 0, 0), e + Vector3(0.03, 0, 0)], 0.026, 10)
	for x: float in [-1.35, 0.0, 1.35]:                                                             # brackets under the counter
		b.box(IRON, Vector3(x, 0.81, 1.238), Vector3(0.03, 0.26, 0.02)); b.box(IRON, Vector3(x, 0.928, 1.43), Vector3(0.03, 0.022, 0.4))
		V._flat(b, IRON, Vector3(x, 0.7, 1.245), Vector3(x, 0.92, 1.58), 0.024, 0.016)
	for s in [4, 5, 6]:
		var cups: Array = V._solids(b, s); b.clear(s)
		for c: Array in cups: _mug(b, s, _at(c[0].origin.x, 1.02, c[0].origin.z, Basis(Vector3.UP, c[0].origin.x * 5.0)))
	for i in 8: _flap(b, RED if i % 2 else CREAM, Vector3(-1.8 + i * 0.45, 2.57, 2.068), 0.45, 0.13)
	b.clear(PIPE)
	b.lathe(PIPE, [Vector2(0.21, 2.6), Vector2(0.21, 2.615), Vector2(0.14, 2.66), Vector2(0.112, 2.72), Vector2(0.105, 2.72), Vector2(0.105, 3.4), Vector2(0.115, 3.4), Vector2(0.115, 3.46), Vector2(0.105, 3.46), Vector2(0.105, 4.0), Vector2(0.115, 4.0), Vector2(0.115, 4.06), Vector2(0.105, 4.06), Vector2(0.105, 4.36), Vector2(0.0, 4.34)], 24, _at(-2.4, 0, -0.6))
	b.lathe(PIPE, [Vector2(0.0, 4.41), Vector2(0.205, 4.43), Vector2(0.21, 4.44), Vector2(0.21, 4.455), Vector2(0.16, 4.51), Vector2(0.05, 4.575), Vector2(0.02, 4.6), Vector2(0.0, 4.6)], 24, _at(-2.4, 0, -0.6))
	for i in 3:
		var d := Vector3(sin(i * TAU / 3.0), 0, cos(i * TAU / 3.0)) * 0.108
		b.box(PIPE, Vector3(-2.4, 4.38, -0.6) + d, Vector3(0.02, 0.14, 0.008), Basis(Vector3.UP, i * TAU / 3.0))

static func _mug(b: T.Build, s: int, f: Transform3D) -> void:
	b.lathe(s, [Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.05, 0.006), Vector2(0.052, 0.12), Vector2(0.049, 0.125), Vector2(0.046, 0.12), Vector2(0.045, 0.02), Vector2(0.0, 0.018)], 18, f)
	V._tube(b, s, V._smooth([f * Vector3(0.049, 0.1, 0), f * Vector3(0.078, 0.095, 0), f * Vector3(0.082, 0.06, 0), f * Vector3(0.05, 0.03, 0)], 3), 0.007, 6)

## one stripe of a scalloped awning edge, hanging from `at` (its left end) along +x
static func _flap(b: T.Build, s: int, at: Vector3, w: float, h: float) -> void:
	const N := 8
	for back: float in [1.0, -1.0]:
		var base := b.v[s].size(); var off := Vector3(0, 0, 0.004 * back)
		for i in N + 1:
			var u := float(i) / N; var drop := h * (0.45 + 0.55 * sqrt(maxf(1.0 - pow(2.0 * u - 1.0, 2.0), 0.0)))
			b.vert(s, at + Vector3(u * w, 0, 0) + off, Vector3(0, 0.15, back).normalized())
			b.vert(s, at + Vector3(u * w, -drop, 0.012) + off, Vector3(0, 0.1, back).normalized())
		for i in N:
			var k := base + i * 2
			b.tri(s, k, k + 1, k + 3); b.tri(s, k, k + 3, k + 2)

static func _office(b: T.Build) -> void:
	const LOW := 0; const IRON := 1; const HIGH := 2; const DOOR := 5; const STEEL := 7; const YELLOW := 8; const DOOR2 := 9; const WHITE := 10
	_box(b, LOW, IRON, Vector3.ZERO); _box(b, HIGH, IRON, Vector3(0.6, 2.6, -0.1))
	b.keep(IRON, func(p: Vector3) -> bool: return not (p.y > 5.255 and p.x > 2.2 and p.z > -0.05))
	var fan := _at(2.6, 5.55, 0.0, FRONT)                                                              # the cooler: a cowl, five blades, a wire guard, side louvres
	b.lathe(IRON, [Vector2(0.27, 0.0), Vector2(0.275, 0.03), Vector2(0.295, 0.03), Vector2(0.295, 0.0)], 32, fan)
	b.lathe(IRON, [Vector2(0.27, 0.004), Vector2(0.0, 0.004)], 32, fan)
	for i in 5: b.box(STEEL, fan * (Basis(Vector3.UP, i * TAU / 5.0) * Vector3(0.14, 0.014, 0)), Vector3(0.2, 0.11, 0.006), Basis(Vector3.BACK, -i * TAU / 5.0) * Basis(Vector3.RIGHT, 0.12))
	b.lathe(STEEL, [Vector2(0.05, 0.0), Vector2(0.045, 0.026), Vector2(0.0, 0.028)], 16, fan)
	for r: float in [0.09, 0.16, 0.23]: b.lathe(IRON, [Vector2(r - 0.004, 0.036), Vector2(r - 0.004, 0.042), Vector2(r + 0.004, 0.042), Vector2(r + 0.004, 0.036)], 28, fan)
	for a: float in [0.0, PI / 2]: b.box(IRON, Vector3(2.6, 5.55, 0.036), Vector3(0.56, 0.01, 0.008), Basis(Vector3.BACK, a))
	for i in 5:
		for x: float in [2.1, 3.1]: b.box(WHITE, Vector3(x, 5.36 + i * 0.09, -0.4), Vector3(0.03, 0.03, 0.6), Basis(Vector3.BACK, 0.5 * signf(x - 2.6)))
	for d: Array in [[DOOR, Vector3(0, 1.1, 1.28), 0.475, 1.05], [DOOR2, Vector3(0, 3.75, 1.18), 0.475, 1.0]]:       # doors: a frame, raised panels, hinges, a kick plate
		var c: Vector3 = d[1]; var s: int = d[0]
		for x: float in [-1.0, 1.0]: b.box(IRON, c + Vector3(x * 0.5, 0, -0.01), Vector3(0.05, d[3] * 2.0 + 0.05, 0.06))
		b.box(IRON, c + Vector3(0, d[3] + 0.03, -0.01), Vector3(1.05, 0.05, 0.06))
		b.box(s, c + Vector3(0, 0.42, 0.006), Vector3(0.62, 0.72, 0.016)); b.box(s, c + Vector3(0, -0.36, 0.006), Vector3(0.62, 0.5, 0.016))
		b.box(STEEL, c + Vector3(0, -d[3] + 0.14, 0.004), Vector3(0.84, 0.18, 0.01))
		for y: float in [-0.7, 0.0, 0.7]: V._tube(b, STEEL, [c + Vector3(-0.468, y - 0.06, 0.006), c + Vector3(-0.468, y + 0.06, 0.006)], 0.013, 8)
	_stairs(b, STEEL, YELLOW, IRON)

static func _stairs(b: T.Build, steel: int, yellow: int, iron: int) -> void:
	b.keep(steel, func(p: Vector3) -> bool: return p.z < 1.245 or (p.x > -0.6 and p.x < 0.6 and p.y < 2.5) or p.y > 2.7)
	b.clear(yellow)
	for i in 9:                                                                                     # treads: a tray with three bars and a nosing
		var c := Vector3(-3.3 + i * 0.3, 0.25 + i * 0.29, 1.75)
		b.box(steel, c + Vector3(0, 0.008, 0), Vector3(0.3, 0.02, 0.88))
		b.box(steel, c + Vector3(-0.143, 0.0, 0), Vector3(0.014, 0.06, 0.88)); b.box(steel, c + Vector3(0.143, 0.0, 0), Vector3(0.014, 0.06, 0.88))
		for k in 3: b.box(steel, c + Vector3(-0.07 + k * 0.07, 0.024, 0), Vector3(0.016, 0.012, 0.8))
	for z: float in [1.3, 2.2]: V._flat(b, iron, Vector3(-3.55, 0.0 + 0.06, z), Vector3(-0.8, 2.62, z), 0.03, 0.16)
	b.box(steel, Vector3(0, 2.665, 1.75), Vector3(1.6, 0.05, 1.0))
	for z: float in [1.27, 2.23]: b.box(iron, Vector3(0, 2.63, z), Vector3(1.6, 0.12, 0.03))
	for x: float in [-0.785, 0.785]: b.box(iron, Vector3(x, 2.63, 1.75), Vector3(0.03, 0.12, 0.96))
	for i in 7: b.box(steel, Vector3(-0.66 + i * 0.22, 2.694, 1.75), Vector3(0.016, 0.01, 0.9))
	for x: float in [-0.7, 0.64]: V._flat(b, iron, Vector3(x, 2.05, 1.25), Vector3(x, 2.58, 2.1), 0.04, 0.03)
	var rise := 0.29 / 0.3; var up := func(x: float) -> float: return 0.28 + (x + 3.3) * rise
	V._tube(b, yellow, [Vector3(0.64, 0.0, 2.2), Vector3(0.64, 3.55, 2.2)], 0.024, 12); b.lathe(yellow, [Vector2(0.07, 0.0), Vector2(0.07, 0.015), Vector2(0.03, 0.02)], 16, _at(0.64, 0, 2.2))
	for h: float in [0.92, 0.5]:
		var top := 2.69 + h
		var pts: Array = [Vector3(-3.4, up.call(-3.4) + h, 2.2)]
		pts.append_array(V._smooth([Vector3(-1.0, up.call(-1.0) + h - 0.02, 2.2), Vector3(-0.78, top - 0.03, 2.2), Vector3(-0.6, top, 2.2)], 4)); pts.append(Vector3(0.64, top, 2.2))
		V._tube(b, yellow, pts, 0.022, 12)
	for x: float in [-3.4, -2.5, -1.6, -0.76]: V._tube(b, yellow, [Vector3(x, maxf(minf(up.call(x), 2.69) - 0.12, 0.0), 2.2), Vector3(x, minf(up.call(x) + 0.92, 3.6), 2.2)], 0.022, 12)
	V._ball(b, yellow, Vector3(-3.4, up.call(-3.4) + 0.92, 2.2), 0.024)
	V._tube(b, yellow, [Vector3(0.64, 3.61, 2.2), Vector3(0.64, 3.5, 2.2)], 0.024, 12); V._ball(b, yellow, Vector3(0.64, 3.61, 2.2), 0.024)
	for z: float in [-1.2, 1.0]:                                                                    # the roof rails: a middle rail and foot plates
		V._tube(b, yellow, V._smooth([Vector3(-2.2, 5.2, z), Vector3(-2.2, 6.0, z), Vector3(-2.12, 6.09, z), Vector3(-1.9, 6.1, z), Vector3(2.5, 6.1, z), Vector3(2.72, 6.09, z), Vector3(2.8, 6.0, z), Vector3(2.8, 5.2, z)], 3), 0.022, 12)
		V._tube(b, yellow, [Vector3(-2.2, 5.66, z), Vector3(2.8, 5.66, z)], 0.017, 10)
		for x: float in [-2.2, -0.6, 1.2, 2.8]:
			if absf(x) < 2.0: V._tube(b, yellow, [Vector3(x, 5.2, z), Vector3(x, 6.1, z)], 0.02, 10)
			b.box(yellow, Vector3(x, 5.21, z), Vector3(0.12, 0.016, 0.12))
			for k: float in [-0.042, 0.042]: b.bolt(iron, Vector3(x + k, 5.218, z), Vector3.UP, 0.01)

static func _rack(b: T.Build) -> void:
	const WOOD := 0; const RED := 2; const CREAM := 3
	b.clear(WOOD)
	for x: float in [-1.5, 1.5]:
		V._turned(b, WOOD, [Vector2(0.066, 0.0), Vector2(0.066, 0.6), Vector2(0.06, 1.2), Vector2(0.062, 1.8), Vector2(0.058, 2.36), Vector2(0.045, 2.392), Vector2(0.0, 2.4)], 18, _at(x, 0, 0))
		for i in 4: V._tube(b, CREAM, _ring(Vector3(x, 2.29 + i * 0.022, 0), 0.066, 16), 0.011, 6)
		for i in 3: V._tube(b, CREAM, _ring(Vector3(x - signf(x) * (0.085 + i * 0.022), 2.35, 0), 0.052, 14, SIDE), 0.01, 6)
		V._tube(b, WOOD, [Vector3(x, 1.95, 0), Vector3(x - signf(x) * 0.38, 2.33, 0)], 0.024, 10)
	V._turned(b, WOOD, [Vector2(0.0, -1.6), Vector2(0.036, -1.595), Vector2(0.044, -1.57), Vector2(0.046, 0.0), Vector2(0.044, 1.57), Vector2(0.036, 1.595), Vector2(0.0, 1.6)], 16, _at(0, 2.35, 0, SIDE))
	for s in [RED, CREAM]:                                                                          # net floats: a seam and an eye each
		var rows: Array = V._solids(b, s).filter(func(o: Array) -> bool: return absf((o[1] as Vector3).y - 0.18) < 0.03)
		if s == RED: b.clear(s)
		else: b.keep(s, func(p: Vector3) -> bool: return absf(p.x) > 0.8)
		for o: Array in rows:
			var c: Vector3 = o[0].origin
			V._turned(b, s, [Vector2(0.0, -0.09), Vector2(0.03, -0.086), Vector2(0.06, -0.067), Vector2(0.082, -0.036), Vector2(0.088, -0.008), Vector2(0.09, 0.0), Vector2(0.088, 0.008), Vector2(0.082, 0.036), Vector2(0.06, 0.067), Vector2(0.03, 0.086), Vector2(0.018, 0.09), Vector2(0.0, 0.088)], 24, Transform3D(Basis.IDENTITY, c))

static func _ring(at: Vector3, r: float, n: int, turn := Basis.IDENTITY) -> Array:
	var out: Array = []
	for i in n + 1: out.append(at + turn * Vector3(cos(i * TAU / n) * r, 0, sin(i * TAU / n) * r))
	return out

static func _lantern(b: T.Build) -> void:
	const STONE := 0; const IRON := 1; const GLASS := 2; const GLOW := 3; const BRASS := 4; const BUOY := 5
	for s in [IRON, GLASS, GLOW, BRASS, BUOY]: b.clear(s)
	b.lathe(IRON, [Vector2(0.11, 0.2), Vector2(0.11, 0.24), Vector2(0.085, 0.27), Vector2(0.07, 0.36), Vector2(0.066, 0.86), Vector2(0.066, 0.95), Vector2(0.058, 2.3), Vector2(0.066, 2.3), Vector2(0.066, 2.34), Vector2(0.054, 2.34), Vector2(0.046, 3.1), Vector2(0.056, 3.1), Vector2(0.056, 3.16), Vector2(0.036, 3.2)], 24)
	for i in 4: b.bolt(BRASS, Vector3(sin(i * TAU / 4 + 0.785) * 0.095, 0.24, cos(i * TAU / 4 + 0.785) * 0.095), Vector3.UP, 0.012)
	V._turned(b, BRASS, [Vector2(0.068, 0.875), Vector2(0.09, 0.882), Vector2(0.1, 0.9), Vector2(0.09, 0.918), Vector2(0.068, 0.925)], 24)
	var arc: Array = []
	for i in 17: arc.append(Vector3(0.35 - cos(i * PI / 16.0) * 0.35, 3.2 + sin(i * PI / 16.0) * 0.352, 0))
	V._tube(b, IRON, arc, 0.031, 14)
	V._tube(b, IRON, V._smooth([Vector3(0.045, 2.98, 0), Vector3(0.16, 3.06, 0), Vector3(0.2, 3.2, 0), Vector3(0.12, 3.4, 0)], 4), 0.011, 8)      # a scroll in the crook of the arm
	V._tube(b, IRON, [Vector3(0.7, 3.2, 0), Vector3(0.7, 3.06, 0)], 0.013, 10); V._ball(b, BRASS, Vector3(0.7, 3.18, 0), 0.036)
	var f := _at(0.7, 0, 0)
	V._turned(b, IRON, preload("res://scripts/level/g932/g932.gd").up([Vector2(0.0, 3.085), Vector2(0.03, 3.08), Vector2(0.045, 3.05), Vector2(0.09, 3.03), Vector2(0.14, 2.99), Vector2(0.16, 2.965), Vector2(0.158, 2.957), Vector2(0.13, 2.96), Vector2(0.0, 2.962)]), 28, f)   # g932
	b.lathe(GLASS, [Vector2(0.105, 2.61), Vector2(0.118, 2.66), Vector2(0.12, 2.78), Vector2(0.118, 2.9), Vector2(0.105, 2.95)], 24, f)
	V._ball(b, GLOW, Vector3(0.7, 2.78, 0), 0.07)
	b.lathe(BRASS, [Vector2(0.0, 2.545), Vector2(0.03, 2.55), Vector2(0.06, 2.565), Vector2(0.12, 2.57), Vector2(0.122, 2.6), Vector2(0.108, 2.61), Vector2(0.0, 2.612)], 24, f)
	for i in 4:
		var d := Vector3(sin(i * TAU / 4 + 0.785), 0, cos(i * TAU / 4 + 0.785)) * 0.122
		V._tube(b, BRASS, [f * (d + Vector3(0, 2.6, 0)), f * (d + Vector3(0, 2.955, 0))], 0.0075, 8)
	V._tube(b, BRASS, _ring(Vector3(0.7, 2.78, 0), 0.124, 28), 0.005, 6)
	V._tube(b, IRON, [Vector3(0.7, 2.61, 0), Vector3(0.7, 2.72, 0)], 0.018, 10)
	V._tube(b, BUOY, _ring(Vector3(0, 1.6, 0.1), 0.268, 44, FRONT), 0.06, 16)                         # the lifebuoy: canvas bands and a grab line
	for i in 4:
		var a := i * TAU / 4 + 0.785; var band: Array = []
		for k in 3: band.append(Vector3(cos(a + (k - 1) * 0.12) * 0.268, 1.6 + sin(a + (k - 1) * 0.12) * 0.268, 0.1))
		V._tube(b, STONE, band, 0.0635, 16)
		var line: Array = []
		for k in 9:
			var t := k / 8.0; var aa := a + t * TAU / 4
			line.append(Vector3(cos(aa), sin(aa), 0) * (0.335 - 0.02 * sin(t * PI)) + Vector3(0, 1.6, 0.1))
		V._tube(b, STONE, line, 0.008, 6)
	b.box(IRON, Vector3(0, 1.79, 0.11), Vector3(0.03, 0.03, 0.13)); b.box(IRON, Vector3(0, 1.81, 0.172), Vector3(0.03, 0.07, 0.012))

static func _kiosk(b: T.Build) -> void:
	const FOOT := 0; const WALL := 1; const ROOF := 2; const WOOD := 4; const IRON := 7; const WHITE := 8; const CREAM := 10; const RED := 11; const PIPE := 13
	for x: float in [-1.0, 1.0]:                                                                    # corner posts, a skirting, boards down the sides and back
		for z: float in [-0.8, 0.8]: b.box(WALL, Vector3(x * 0.985, 1.35, z * 0.985), Vector3(0.09, 2.38, 0.09))
		for i in 4: b.box(WALL, Vector3(x * 1.008, 1.35, -0.48 + i * 0.32), Vector3(0.04, 2.3, 0.05))
		b.box(WALL, Vector3(x * 1.006, 0.26, 0), Vector3(0.03, 0.16, 1.5))
	b.box(WALL, Vector3(0, 0.26, 0.806), Vector3(1.9, 0.16, 0.03)); b.box(WALL, Vector3(0, 0.7, 0.806), Vector3(1.3, 0.5, 0.036))
	b.box(FOOT, Vector3(0.1, 1.15, -0.806), Vector3(0.94, 1.94, 0.02)); b.box(WALL, Vector3(0.1, 1.15, -0.815), Vector3(0.84, 1.86, 0.03))   # a back door
	b.box(WALL, Vector3(0.1, 1.55, -0.832), Vector3(0.56, 0.7, 0.016)); b.box(WALL, Vector3(0.1, 0.68, -0.832), Vector3(0.56, 0.6, 0.016))
	V._ball(b, 6, Vector3(0.43, 1.1, -0.86), 0.03); b.lathe(6, [Vector2(0.034, 0.0), Vector2(0.034, -0.012), Vector2(0.012, -0.014), Vector2(0.012, -0.04)], 16, _at(0.43, 1.1, -0.83, FRONT))
	for y: float in [0.4, 1.15, 1.9]: V._tube(b, IRON, [Vector3(-0.325, y - 0.05, -0.836), Vector3(-0.325, y + 0.05, -0.836)], 0.012, 8)
	for i in 6: b.box(ROOF, Vector3(-0.95 + i * 0.38, 2.722, 0), Vector3(0.035, 0.034, 1.88))          # roof seams, an edge trim
	b.box(ROOF, Vector3(0, 2.545, 0), Vector3(2.26, 0.03, 1.86))
	for x: float in [-0.7, 0.7]:
		b.box(IRON, Vector3(x, 1.09, 0.812), Vector3(0.026, 0.22, 0.016)); V._flat(b, IRON, Vector3(x, 1.0, 0.818), Vector3(x, 1.195, 1.02), 0.022, 0.014)
	for i in 6: _flap(b, RED if i % 2 else CREAM, Vector3(-1.005 + i * 0.335, 2.205, 1.448), 0.335, 0.1)
	b.keep(WHITE, func(p: Vector3) -> bool: return p.y < 1.8)
	b.lathe(WHITE, [Vector2(0.07, 2.71), Vector2(0.07, 2.725), Vector2(0.026, 2.735), Vector2(0.019, 2.8), Vector2(0.019, 3.6), Vector2(0.013, 3.62), Vector2(0.013, 4.56), Vector2(0.02, 4.57), Vector2(0.02, 4.59), Vector2(0.0, 4.6)], 14, _at(-0.8, 0, -0.6))
	b.clear(PIPE)
	V._tube(b, PIPE, V._smooth([Vector3(0.9, 2.58, -0.8), Vector3(0.9, 2.5, -0.82), Vector3(0.9, 2.3, -0.82), Vector3(0.9, 0.3, -0.82), Vector3(0.9, 0.2, -0.83), Vector3(0.9, 0.13, -0.88)], 3), 0.038, 14)
	for y: float in [0.5, 1.3, 2.1]: b.lathe(IRON, [Vector2(0.04, -0.016), Vector2(0.045, -0.016), Vector2(0.045, 0.016), Vector2(0.04, 0.016)], 16, _at(0.9, y, -0.82))

static func _yagi(b: T.Build) -> void:
	const BASE := 0; const RED := 1; const WHITE := 2; const IRON := 5
	for s in [BASE, RED, WHITE]: b.clear(s)
	b.lathe(BASE, [Vector2(0.35, -0.005), Vector2(0.35, 0.09), Vector2(0.335, 0.105), Vector2(0.16, 0.115), Vector2(0.16, 0.13), Vector2(0.12, 0.145), Vector2(0.09, 0.145)], 32)
	for i in 8: b.bolt(IRON, Vector3(sin(i * TAU / 8) * 0.25, 0.112, cos(i * TAU / 8) * 0.25), Vector3.UP, 0.022)
	for i in 7:
		var y := 0.149 + i * 0.979
		b.lathe(RED if i % 2 == 0 else WHITE, [Vector2(0.083, y), Vector2(0.083, y + 0.979)], 20)
		if i > 0:                                                                                 # bolted collars where the sections meet
			b.lathe(BASE, [Vector2(0.083, y - 0.03), Vector2(0.095, y - 0.03), Vector2(0.095, y + 0.03), Vector2(0.083, y + 0.03)], 20)
			for k: float in [-1.0, 1.0]: b.bolt(IRON, Vector3(k * 0.093, y, 0), Vector3(k, 0, 0), 0.014)
