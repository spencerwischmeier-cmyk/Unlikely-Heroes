extends RefCounted
## seat584: the kit's furniture and small gear hold up close (PC tier only; `--no-seat584` = as before): benches (slab
## legs), Vesk's workbench, the rocking chair on the porch (kinked rockers), gull nests (square sticks round a white
## dome), flag poles, lamp posts (twelve-sided, a box for a hat) and small dishes' stands. Same outer sizes, places,
## materials and colliders; the flag, banners, lamps' glass panes and the dish itself are left alone.
## Kit.place calls dress() on each model; every copy shares one mesh.
const T := preload("res://scripts/level/tall532/tall532.gd")
const V := preload("res://scripts/level/volt558/volt558.gd")
const Device := preload("res://scripts/device.gd")
const SIDE := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))       # a lathe's y runs along +x

static var ON := not OS.get_cmdline_user_args().has("--no-seat584")
static var _made := {}

static func dress(prop: String, model: Node) -> void:
	if not ON or not prop in ["bench", "workbench", "porch_chair", "gull_nest", "flag_pole", "lamp_post", "dish_small"]: return
	if Device.tier() != "pc" or Device.lite(): return
	var mi := model.find_child(prop + "_body", true, false) as MeshInstance3D
	if mi == null or mi.mesh == null: return
	if not _made.has(prop):
		_made[prop] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("seat584 " + prop, func() -> Mesh:     # load614: kept on disk
			var b := T.Build.new(mi.mesh)
			match prop:
				"bench": _bench(b)
				"workbench": _workbench(b)
				"porch_chair": _chair(b)
				"gull_nest": _nest(b)
				"flag_pole": _pole(b)
				"lamp_post": _lamp(b)
				"dish_small": _stand(b)
			return b.done(), preload("res://scripts/level/load614/load614_mesh.gd").mats(mi.mesh))
	mi.mesh = _made[prop]

static func _at(x: float, y: float, z: float, turn := Basis.IDENTITY) -> Transform3D: return Transform3D(turn, Vector3(x, y, z))

## cast-iron ends with curved legs, a scroll and feet; the slats keep their boards and get bolts and a middle rail
static func _bench(b: T.Build) -> void:
	const IRON := 0; const BRASS := 1; const WOOD := 2
	b.clear(IRON); b.clear(BRASS)
	for x: float in [-0.85, 0.85]:
		V._tube(b, IRON, V._smooth([Vector3(x, 0.03, 0.25), Vector3(x, 0.14, 0.205), Vector3(x, 0.28, 0.215), Vector3(x, 0.39, 0.25), Vector3(x, 0.415, 0.22), Vector3(x, 0.412, 0.1), Vector3(x, 0.41, -0.2)], 5), 0.024, 12)
		V._tube(b, IRON, V._smooth([Vector3(x, 0.03, -0.25), Vector3(x, 0.16, -0.2), Vector3(x, 0.41, -0.215), Vector3(x, 0.66, -0.262), Vector3(x, 0.93, -0.335)], 5), 0.026, 12)
		V._ball(b, IRON, Vector3(x, 0.93, -0.335), 0.028)
		var curl: Array = []                                                                      # the scroll between the legs
		for i in 23:
			var a := i * 0.42; var r := 0.105 - i * 0.0036
			curl.append(Vector3(x, 0.235 + sin(a) * r, 0.0 + cos(a) * r))
		V._tube(b, IRON, curl, 0.011, 8)
		V._tube(b, IRON, V._smooth([Vector3(x, 0.15, 0.205), Vector3(x, 0.115, 0.08), Vector3(x, 0.115, -0.08), Vector3(x, 0.15, -0.2)], 4), 0.014, 10)
		b.box(IRON, Vector3(x, 0.375, 0.0), Vector3(0.02, 0.07, 0.03))
		for z: float in [-0.25, 0.245]:
			b.lathe(IRON, [Vector2(0.034, 0.0), Vector2(0.034, 0.012), Vector2(0.024, 0.03)], 14, _at(x, 0, z))
		for z: float in [-0.18, 0.0, 0.18]: b.bolt(BRASS, Vector3(x, 0.475, z), Vector3.UP, 0.014)
		for s: Array in [[0.64, -0.266], [0.82, -0.302]]: b.bolt(BRASS, Vector3(x, s[0], s[1]), Vector3(0, 0.19, 0.98).normalized(), 0.014)
		var o := x * 1.04
		V._tube(b, BRASS, V._smooth([Vector3(o, 0.6, -0.245), Vector3(o, 0.625, -0.1), Vector3(o, 0.63, 0.08), Vector3(o, 0.612, 0.19), Vector3(o, 0.565, 0.225), Vector3(o, 0.455, 0.222)], 5), 0.021, 14)
		V._ball(b, BRASS, Vector3(o, 0.6, -0.245), 0.024)
		b.lathe(BRASS, [Vector2(0.034, 0.473), Vector2(0.034, 0.482), Vector2(0.022, 0.492)], 14, _at(o, 0, 0.222))
	b.box(IRON, Vector3(0, 0.417, 0), Vector3(0.05, 0.016, 0.5))
	V._tube(b, IRON, [Vector3(-0.85, 0.115, 0), Vector3(0.85, 0.115, 0)], 0.012, 10)

static func _workbench(b: T.Build) -> void:
	const IRON := 1; const SHELF := 2; const BRASS := 4; const STEEL := 5; const RED := 6; const TEAL := 7
	b.keep(IRON, func(p: Vector3) -> bool: return p.y < 0.865)
	b.keep(STEEL, func(_p: Vector3) -> bool: return false)
	b.keep(BRASS, func(p: Vector3) -> bool: return p.x < 0.5)
	b.clear(TEAL)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.36, 0.36]:
			b.box(IRON, Vector3(x, 0.008, z), Vector3(0.13, 0.016, 0.13)); b.bolt(STEEL, Vector3(x * 0.955, 0.016, z * 0.9), Vector3.UP, 0.011)
			V._flat(b, IRON, Vector3(x * 0.97, 0.64, z), Vector3(x * 0.76, 0.85, z), 0.022, 0.03)
			for y: float in [0.3, 0.79]: b.bolt(STEEL, Vector3(x, y, z * 1.112), Vector3(0, 0, signf(z)), 0.012)
		b.box(IRON, Vector3(x, 0.8, 0), Vector3(0.05, 0.06, 0.66))
	for z: float in [-0.375, 0.375]: b.box(SHELF, Vector3(0, 0.29, z), Vector3(2.0, 0.05, 0.012))
	# the lamp: a weighted foot, two arms with springs and knuckles, a flared shade
	V._turned(b, IRON, [Vector2(0.09, 0.96), Vector2(0.09, 0.972), Vector2(0.075, 0.984), Vector2(0.02, 0.992), Vector2(0.0, 0.993)], 26, _at(0.2, 0, -0.32))
	var knee := Vector3(0.3, 1.395, -0.245); var foot := Vector3(0.2, 1.0, -0.32); var head := Vector3(0.485, 1.422, -0.07)
	for k: float in [-0.012, 0.012]:
		V._tube(b, IRON, [foot + Vector3(k, 0, 0), knee + Vector3(k, 0, 0)], 0.0055, 8); V._tube(b, IRON, [knee + Vector3(0, k, 0), head + Vector3(0, k, 0)], 0.0055, 8)
	for p: Vector3 in [foot, knee, head]: V._tube(b, BRASS, [p - Vector3(0.022, 0, 0), p + Vector3(0.022, 0, 0)], 0.013, 12)
	V._tube(b, STEEL, _coil(foot.lerp(knee, 0.12) + Vector3(0, 0, 0.018), foot.lerp(knee, 0.42) + Vector3(0, 0, 0.018), 0.008, 9), 0.0022, 5)
	var down := (Vector3(0.52, 1.3, 0.0) - head).normalized()
	var f := Transform3D(Basis(Quaternion(Vector3.UP, down)), head)
	V._turned(b, TEAL, [Vector2(0.0, -0.012), Vector2(0.02, -0.01), Vector2(0.028, 0.0), Vector2(0.03, 0.03), Vector2(0.04, 0.045), Vector2(0.062, 0.075), Vector2(0.078, 0.11), Vector2(0.085, 0.145), Vector2(0.082, 0.145), Vector2(0.072, 0.108), Vector2(0.05, 0.07), Vector2(0.0, 0.05)], 28, f)
	# the spanner, the vice, the toolbox's fittings
	var j := Vector3(0.4, 0.972, 0.03); var e := Vector3(-0.09, 0.972, 0.205); var u := (e - j).normalized(); var side := u.cross(Vector3.UP)
	b.box(STEEL, j.lerp(e, 0.48), Vector3(0.36, 0.014, 0.026), Basis(u, Vector3.UP, u.cross(Vector3.UP)))
	V._tube(b, STEEL, _ring(j, 0.045, 24), 0.0145, 8)
	for k: float in [-1.0, 1.0]: b.box(STEEL, e + side * k * 0.024 + u * 0.006, Vector3(0.062, 0.018, 0.018), Basis(u, Vector3.UP, side).rotated(Vector3.UP, k * 0.3))
	b.box(BRASS, Vector3(0.85, 0.968, 0.33), Vector3(0.22, 0.016, 0.24)); b.lathe(BRASS, [Vector2(0.085, 0.97), Vector2(0.08, 0.995), Vector2(0.055, 1.005), Vector2(0.055, 1.02)], 24, _at(0.85, 0, 0.32))
	b.box(BRASS, Vector3(0.85, 1.035, 0.32), Vector3(0.11, 0.05, 0.24)); b.box(BRASS, Vector3(0.85, 1.07, 0.418), Vector3(0.22, 0.06, 0.044)); b.box(BRASS, Vector3(0.85, 1.045, 0.5), Vector3(0.22, 0.11, 0.05))
	b.box(BRASS, Vector3(0.85, 1.075, 0.26), Vector3(0.12, 0.05, 0.09))
	for q: Array in [[0.442, 1.08], [0.473, 1.08]]: b.box(STEEL, Vector3(0.85, q[1], q[0]), Vector3(0.215, 0.036, 0.008))
	V._tube(b, STEEL, [Vector3(0.85, 1.025, 0.44), Vector3(0.85, 1.025, 0.56)], 0.016, 14); V._tube(b, STEEL, [Vector3(0.71, 1.03, 0.552), Vector3(0.99, 1.03, 0.552)], 0.007, 10)
	for x: float in [0.71, 0.99]: V._ball(b, STEEL, Vector3(x, 1.03, 0.552), 0.012)
	for x: float in [0.755, 0.945]: b.bolt(STEEL, Vector3(x, 0.976, 0.24), Vector3.UP, 0.012)
	b.box(RED, Vector3(-0.65, 1.125, -0.15), Vector3(0.562, 0.012, 0.272))
	for x: float in [-0.82, -0.48]: b.box(STEEL, Vector3(x, 1.115, -0.016), Vector3(0.04, 0.06, 0.01)); b.box(STEEL, Vector3(x, 1.14, -0.01), Vector3(0.03, 0.014, 0.014))
	V._tube(b, STEEL, V._smooth([Vector3(-0.75, 1.195, -0.15), Vector3(-0.745, 1.255, -0.15), Vector3(-0.71, 1.29, -0.15), Vector3(-0.59, 1.29, -0.15), Vector3(-0.555, 1.255, -0.15), Vector3(-0.55, 1.195, -0.15)], 4), 0.011, 10)
	V._tube(b, IRON, [Vector3(-0.7, 1.291, -0.15), Vector3(-0.6, 1.291, -0.15)], 0.016, 12)

static func _coil(p: Vector3, q: Vector3, r: float, turns: int) -> Array:
	var d := (q - p).normalized(); var a := d.cross(Vector3.RIGHT).normalized(); var c := d.cross(a); var out: Array = []
	for i in turns * 7 + 1: out.append(p.lerp(q, float(i) / (turns * 7)) + (a * cos(i * TAU / 7.0) + c * sin(i * TAU / 7.0)) * r)
	return out

static func _ring(at: Vector3, r: float, n: int) -> Array:
	var out: Array = []
	for i in n + 1: out.append(at + Vector3(cos(i * TAU / n), 0, sin(i * TAU / n)) * r)
	return out

static func _chair(b: T.Build) -> void:
	const WOOD := 0; const ARM := 1; const CLOTH := 2
	for s in 3: b.clear(s)
	for x: float in [-0.33, 0.33]:
		var run: Array = []
		for i in 17:
			var z := lerpf(-0.42, 0.375, i / 16.0); run.append(Vector3(x, 0.026 + z * z * 0.52, z))
		V._tube(b, WOOD, run, 0.025, 12); V._ball(b, WOOD, run[0], 0.027); V._ball(b, WOOD, run[-1], 0.027)
		for z: float in [-0.2, 0.22]: _turn(b, WOOD, Vector3(x, 0.04 + z * z * 0.5, z), Vector3(x, 0.44, z), 0.023)
		_turn(b, WOOD, Vector3(x, 0.44, -0.262), Vector3(x, 0.985, -0.428), 0.024); V._ball(b, WOOD, Vector3(x, 0.985, -0.428), 0.026)
		V._tube(b, WOOD, [Vector3(x, 0.23, -0.2), Vector3(x, 0.23, 0.22)], 0.012, 10)
		_turn(b, WOOD, Vector3(x * 1.08, 0.46, 0.2), Vector3(x * 1.08, 0.668, 0.2), 0.018)
		var at := Vector3(x * 1.08, 0.683, 0.0)                                                    # a paddle arm, wide and round in front
		_skin(b, ARM, 14, 18, func(u: float, v: float) -> Vector3:
			var z := lerpf(-0.31, 0.225, v); var w := lerpf(0.02, 0.035, smoothstep(0.2, 0.85, v)) * sqrt(maxf(1.0 - pow(absf(v * 2.0 - 1.0), 7.0), 0.0))
			var a := u * TAU; var c := cos(a); var t := sin(a)
			return at + Vector3(signf(c) * pow(absf(c), 0.6) * w, signf(t) * pow(absf(t), 0.6) * 0.016 * sqrt(maxf(1.0 - pow(absf(v * 2.0 - 1.0), 9.0), 0.0)) - 0.03 * maxf(v - 0.85, 0.0), z))
	for z: float in [-0.2, 0.22]: V._tube(b, WOOD, [Vector3(-0.33, 0.29, z), Vector3(0.33, 0.29, z)], 0.013, 10)
	for i in 5: b.box(WOOD, Vector3(0, 0.45, -0.226 + i * 0.113), Vector3(0.7 if i < 4 else 0.68, 0.034, 0.105))
	for z: float in [-0.24, 0.24]: b.box(WOOD, Vector3(0, 0.42, z), Vector3(0.62, 0.05, 0.03))
	for s: Vector2 in [Vector2(0.6, -0.31), Vector2(0.74, -0.353), Vector2(0.9, -0.402)]:              # three bowed slats
		var h := 0.052 if s.y > -0.4 else 0.075
		_skin(b, WOOD, 12, 10, func(u: float, v: float) -> Vector3:
			var a := u * TAU; var c := cos(a); var t := sin(a); var bow := 1.0 - pow(v * 2.0 - 1.0, 2.0)
			var up := signf(t) * pow(absf(t), 0.5) * (h + (0.02 * bow if t > 0.0 and h > 0.06 else 0.0)); var out := signf(c) * pow(absf(c), 0.5) * 0.01
			return Vector3(lerpf(-0.33, 0.33, v), s.x + up * 0.957 + out * 0.29, s.y - 0.028 * bow - up * 0.29 + out * 0.957))
	var c0 := Vector3(0, 0.52, 0.02)                                                                # the cushion: puffed, piped round the edge, buttoned
	var edge := func(a: float) -> Vector2: return Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.28) * 0.285, signf(sin(a)) * pow(absf(sin(a)), 0.28) * 0.245)
	_skin(b, CLOTH, 36, 12, func(u: float, v: float) -> Vector3:
		var e: Vector2 = edge.call(u * TAU); var y := -cos(v * PI); var r := pow(sin(v * PI), 0.45)
		var p := e * r; var dent := 0.0
		for bx: float in [-0.11, 0.11]:
			for bz: float in [-0.1, 0.1]: dent += 0.016 * exp(-p.distance_squared_to(Vector2(bx, bz)) * 900.0)
		return c0 + Vector3(p.x, signf(y) * pow(absf(y), 0.8) * 0.05 - (dent if y > 0.0 else 0.0), p.y))
	var pipe: Array = []
	for i in 41:
		var e: Vector2 = edge.call(i * TAU / 40.0); pipe.append(c0 + Vector3(e.x, 0, e.y))
	V._tube(b, CLOTH, pipe, 0.007, 6)
	for bx: float in [-0.11, 0.11]:
		for bz: float in [-0.1, 0.1]: V._turned(b, ARM, [Vector2(0.013, 0.0), Vector2(0.011, 0.006), Vector2(0.0, 0.008)], 12, _at(bx, 0.553, bz + 0.02))

## a turned spindle: slim at both ends, a bead near each
static func _turn(b: T.Build, s: int, p: Vector3, q: Vector3, r: float) -> void:
	var l := p.distance_to(q)
	V._turned(b, s, [Vector2(r * 0.8, 0.0), Vector2(r * 0.8, l * 0.12), Vector2(r * 1.15, l * 0.16), Vector2(r * 0.75, l * 0.2), Vector2(r, l * 0.5), Vector2(r * 0.75, l * 0.8), Vector2(r * 1.15, l * 0.84), Vector2(r * 0.8, l * 0.88), Vector2(r * 0.8, l)], 14, Transform3D(Basis(Quaternion(Vector3.UP, (q - p) / l)), p))

## bent twigs laid round and round, a straw cup, speckless eggs resting in it
static func _nest(b: T.Build) -> void:
	const STRAW := 3; const EGG := 4
	for s in 5: b.clear(s)
	var rng := RandomNumberGenerator.new(); rng.seed = 584
	for i in 66:
		var t := i / 65.0; var a := rng.randf() * TAU; var span := rng.randf_range(0.7, 1.25)
		var r := lerpf(0.36, 0.45, t) + rng.randf_range(-0.03, 0.04); var y := lerpf(0.02, 0.29, t) + rng.randf_range(-0.01, 0.01)
		var lift := rng.randf_range(-0.05, 0.07); var flare := rng.randf_range(0.0, 0.07); var pts: Array = []
		for k in 6:
			var q := k / 5.0; var aa := a + (q - 0.5) * span; var rr := r + flare * pow(q * 2.0 - 1.0, 2.0)
			pts.append(Vector3(cos(aa) * rr, maxf(y + lift * (q - 0.5) + 0.008 * sin(k * 2.4 + i), 0.012), sin(aa) * rr))
		V._tube(b, i % 3, pts, rng.randf_range(0.008, 0.015), 5)
	_skin(b, STRAW, 30, 9, func(u: float, v: float) -> Vector3:
		const CUP := [Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.38, 0.06), Vector2(0.41, 0.16), Vector2(0.4, 0.25), Vector2(0.35, 0.262), Vector2(0.28, 0.21), Vector2(0.17, 0.178), Vector2(0.08, 0.17), Vector2(0.0, 0.168)]
		var p: Vector2 = CUP[roundi(v * 9.0)]; var a := u * TAU
		return Vector3(cos(a), 0, sin(a)) * p.x * (0.9 if p.x > 0.29 else 1.0) * (1.0 + 0.03 * sin(a * 7.0 + p.y * 30.0)) + Vector3(0, p.y + (0.012 * sin(a * 5.0) if p.x > 0.3 and p.y > 0.2 else 0.0), 0))
	for i in 26:                                                                                    # finer twigs worked over the cup's rim
		var a := rng.randf() * TAU; var span := rng.randf_range(0.6, 1.0); var r := rng.randf_range(0.3, 0.39); var pts: Array = []
		for k in 5: pts.append(Vector3(cos(a + k * 0.25 * span) * (r - 0.02 * k * (i % 2)), 0.262 + rng.randf_range(-0.012, 0.022), sin(a + k * 0.25 * span) * (r - 0.02 * k * (i % 2))))
		V._tube(b, i % 3, pts, rng.randf_range(0.006, 0.011), 5)
	for i in 30:                                                                                    # loose straws over the rim
		var a := rng.randf() * TAU; var r := rng.randf_range(0.24, 0.36); var w := rng.randf_range(0.2, 0.5)
		V._tube(b, 1, [Vector3(cos(a) * r, 0.2 + (r - 0.24) * 0.5, sin(a) * r), Vector3(cos(a + w * 0.5) * (r + 0.03), 0.235 + (r - 0.24) * 0.5, sin(a + w * 0.5) * (r + 0.03)), Vector3(cos(a + w) * (r + 0.05), 0.25 + (r - 0.24) * 0.4, sin(a + w) * (r + 0.05))], 0.004, 4)
	for e: Array in [[-0.08, 0.05, 0.3], [0.1, -0.04, 1.9], [0.02, 0.14, 4.0]]:
		V._turned(b, EGG, [Vector2(0.0, -0.078), Vector2(0.03, -0.073), Vector2(0.052, -0.052), Vector2(0.063, -0.02), Vector2(0.063, 0.006), Vector2(0.054, 0.036), Vector2(0.036, 0.064), Vector2(0.018, 0.079), Vector2(0.0, 0.084)], 18, Transform3D(Basis(Vector3.UP, e[2]) * Basis(Vector3.RIGHT, 1.35), Vector3(e[0], 0.236, e[1])))

static func _pole(b: T.Build) -> void:
	const BRASS := 0; const CHROME := 1
	b.clear(BRASS); b.clear(CHROME)
	b.lathe(BRASS, [Vector2(0.24, 0.0), Vector2(0.24, 0.07), Vector2(0.225, 0.085), Vector2(0.17, 0.1), Vector2(0.15, 0.125), Vector2(0.09, 0.15), Vector2(0.075, 0.2), Vector2(0.075, 0.3), Vector2(0.05, 0.315)], 32)
	for i in 6: b.bolt(CHROME, Vector3(sin(i * TAU / 6) * 0.2, 0.09, cos(i * TAU / 6) * 0.2), Vector3.UP, 0.016)
	b.lathe(CHROME, [Vector2(0.048, 0.28), Vector2(0.044, 2.4), Vector2(0.047, 2.4), Vector2(0.047, 2.45), Vector2(0.041, 2.45), Vector2(0.034, 4.86)], 20)
	V._turned(b, BRASS, [Vector2(0.036, 4.82), Vector2(0.062, 4.835), Vector2(0.062, 4.855), Vector2(0.035, 4.872), Vector2(0.035, 4.89), Vector2(0.062, 4.906), Vector2(0.083, 4.935), Vector2(0.09, 4.97), Vector2(0.083, 5.005), Vector2(0.062, 5.034), Vector2(0.032, 5.054), Vector2(0.0, 5.06)], 24)
	b.box(BRASS, Vector3(0, 1.15, 0.05), Vector3(0.024, 0.05, 0.03)); V._tube(b, BRASS, V._smooth([Vector3(0, 1.06, 0.068), Vector3(0, 1.1, 0.076), Vector3(0, 1.2, 0.076), Vector3(0, 1.24, 0.068)], 3), 0.01, 8)    # a cleat

static func _lamp(b: T.Build) -> void:
	const BRASS := 0; const IRON := 1; const GLOW := 3
	for s in [BRASS, IRON, GLOW]: b.clear(s)
	b.lathe(BRASS, [Vector2(0.272, 0.0), Vector2(0.272, 0.09), Vector2(0.255, 0.11), Vector2(0.225, 0.125), Vector2(0.225, 0.175), Vector2(0.195, 0.2), Vector2(0.15, 0.22)], 36)
	for i in 8: b.bolt(IRON, Vector3(sin(i * TAU / 8 + 0.4) * 0.245, 0.114, cos(i * TAU / 8 + 0.4) * 0.245), Vector3.UP, 0.014)
	b.lathe(IRON, [Vector2(0.19, 0.2), Vector2(0.176, 0.25), Vector2(0.13, 0.32), Vector2(0.1, 0.42), Vector2(0.088, 0.52), Vector2(0.076, 0.54), Vector2(0.07, 1.0), Vector2(0.056, 3.44)], 28)
	for i in 10:                                                                                    # flutes on the shaft
		var d := Vector3(sin(i * TAU / 10), 0, cos(i * TAU / 10))
		V._tube(b, IRON, [d * 0.073 + Vector3(0, 0.56, 0), d * 0.062 + Vector3(0, 2.62, 0)], 0.008, 6)
	for y: float in [1.0, 2.7]: V._turned(b, BRASS, [Vector2(0.06, y - 0.045), Vector2(0.085, y - 0.036), Vector2(0.088, y - 0.02), Vector2(0.105, y), Vector2(0.088, y + 0.02), Vector2(0.085, y + 0.036), Vector2(0.06, y + 0.045)], 28)
	V._tube(b, BRASS, [Vector3(0.05, 2.45, 0), Vector3(0.48, 2.45, 0)], 0.015, 12); V._ball(b, BRASS, Vector3(0.476, 2.45, 0), 0.024)
	V._tube(b, BRASS, V._smooth([Vector3(0.06, 2.6, 0), Vector3(0.12, 2.585, 0), Vector3(0.22, 2.53, 0), Vector3(0.3, 2.462, 0)], 4), 0.009, 8)
	V._turned(b, BRASS, [Vector2(0.056, 3.38), Vector2(0.075, 3.4), Vector2(0.07, 3.42), Vector2(0.11, 3.44), Vector2(0.168, 3.455), Vector2(0.17, 3.5), Vector2(0.15, 3.518), Vector2(0.0, 3.52)], 32)
	for i in 4:
		var d := Vector3(sin(i * TAU / 4 + PI / 4), 0, cos(i * TAU / 4 + PI / 4)) * 0.141
		V._tube(b, BRASS, [d + Vector3(0, 3.5, 0), d + Vector3(0, 3.92, 0)], 0.0125, 10)
	b.lathe(BRASS, [Vector2(0.13, 3.892), Vector2(0.165, 3.892), Vector2(0.165, 3.915), Vector2(0.13, 3.915)], 32)
	V._turned(b, IRON, [Vector2(0.0, 3.905), Vector2(0.195, 3.905), Vector2(0.21, 3.915), Vector2(0.205, 3.93), Vector2(0.17, 3.955), Vector2(0.13, 4.0), Vector2(0.09, 4.06), Vector2(0.045, 4.095), Vector2(0.03, 4.1)], 32)
	V._turned(b, BRASS, [Vector2(0.03, 4.085), Vector2(0.042, 4.1), Vector2(0.03, 4.112), Vector2(0.043, 4.13), Vector2(0.036, 4.15), Vector2(0.014, 4.163), Vector2(0.0, 4.175)], 18)
	V._turned(b, GLOW, [Vector2(0.0, 3.62), Vector2(0.035, 3.626), Vector2(0.07, 3.652), Vector2(0.088, 3.69), Vector2(0.09, 3.71), Vector2(0.083, 3.745), Vector2(0.058, 3.782), Vector2(0.03, 3.797), Vector2(0.0, 3.8)], 24)
	V._tube(b, BRASS, [Vector3(0, 3.52, 0), Vector3(0, 3.635, 0)], 0.026, 14)

static func _stand(b: T.Build) -> void:
	const IRON := 0
	b.keep(IRON, func(p: Vector3) -> bool: return p.y < 0.205)
	V._turned(b, IRON, [Vector2(0.15, 0.2), Vector2(0.145, 0.225), Vector2(0.1, 0.25), Vector2(0.078, 0.32), Vector2(0.07, 0.5), Vector2(0.07, 0.68)], 26)
	b.lathe(IRON, [Vector2(0.07, 0.66), Vector2(0.095, 0.66), Vector2(0.095, 0.74), Vector2(0.075, 0.76), Vector2(0.075, 0.8), Vector2(0.0, 0.8)], 26)
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.23, 0.23]: b.bolt(IRON, Vector3(x, 0.2, z), Vector3.UP, 0.025)
	for a: float in [0.0, PI / 2, PI, PI * 1.5]: b.box(IRON, Basis(Vector3.UP, a) * Vector3(0.13, 0.26, 0), Vector3(0.1, 0.12, 0.014), Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.5))
	V._tube(b, IRON, V._smooth([Vector3(0.02, 0.72, -0.08), Vector3(0.02, 0.62, -0.17), Vector3(0.05, 0.4, -0.16), Vector3(0.12, 0.23, -0.2)], 4), 0.013, 8)      # its cable

## a sheet of points at(u, v), smooth all over; closed shapes just meet themselves
static func _skin(b: T.Build, s: int, nu: int, nv: int, at: Callable) -> void:
	var g: Array[PackedVector3Array] = []
	for j in nv + 1:
		var row := PackedVector3Array()
		for i in nu + 1: row.append(at.call(float(i % nu) / nu, float(j) / nv))
		g.append(row)
	var vol := 0.0                                                                                  # which way is out: the sign of the volume it holds
	for j in nv:
		for i in nu: vol += g[j][i].dot(g[j][i + 1].cross(g[j + 1][i + 1])) + g[j][i].dot(g[j + 1][i + 1].cross(g[j + 1][i]))
	var base := b.v[s].size(); var way := -1.0 if vol < 0.0 else 1.0
	for j in nv + 1:
		for i in nu + 1:
			var jm := clampi(j, 1, nv - 1)
			var du := g[j][(i + 1) % nu] - g[j][(i + nu - 1) % nu]
			if du.length_squared() < 1e-9: du = g[jm][(i + 1) % nu] - g[jm][(i + nu - 1) % nu]
			var n := du.cross(g[mini(j + 1, nv)][i] - g[maxi(j - 1, 0)][i]) * way
			b.vert(s, g[j][i], n.normalized() if n.length_squared() > 1e-14 else Vector3.UP)
	for j in nv:
		for i in nu:
			var c := base + j * (nu + 1) + i; var e := c + nu + 1
			if g[j][i].distance_squared_to(g[j][i + 1]) > 1e-10: b.tri(s, c, c + 1, e + 1)
			if g[j + 1][i].distance_squared_to(g[j + 1][i + 1]) > 1e-10: b.tri(s, c, e + 1, e)
