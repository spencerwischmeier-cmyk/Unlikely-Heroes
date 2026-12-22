extends RefCounted
## yard546: the last boxes in the junkyard's scrap dressing (look68; its tyres, drums, bales and pipes are models already).
## The crushed cars get a dented body, a caved roof on bent pillars, dark windows, seams, bumpers and lamps; the striped
## masts get collars with bolts, angle-iron braces, a chain and a torn cloth pennant; vents and fuse boxes are trim530's.
## Same places, sizes, colours and colliders, no random number drawn. PC tier only, `--no-yard546` turns it off.
const T530 := preload("res://scripts/level/trim530/trim530.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const Bags := preload("res://scripts/level/bags514/bags514.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const Device := preload("res://scripts/device.gd")

const WORN := Vector2(0.55, 0.0)        # bare metal showing on edges
const HOLLOW := Vector2(0.0, 0.7)

static var ON := not OS.get_cmdline_user_args().has("--no-yard546")

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func vent(K: Dictionary, T: Transform3D, y: float) -> void:
	T530.vent(K, T * Transform3D(Basis.from_scale(Vector3(0.75 / 0.7, 1, 1)), Vector3.ZERO), y, K.metal, Color(0.34, 0.34, 0.36))

static func fuse_box(K: Dictionary, T: Transform3D, x: float) -> void:
	T530.fuse_box(K, T, x, Color(0.4, 0.42, 0.36))

# ------------------------------------------------------------------ the crushed cars
## T at the wall foot; the car lies along x with its nose at +x, its middle 1 m out. c: body, c2: roof and bonnet
static func car(K: Dictionary, T: Transform3D, c: Color, c2: Color) -> void:
	var at := T * T530._at(Vector3(0, 0, 1.0), Vector3(0, 0.04, 0))
	K.add.call(T530._once("car", _car), JK.mat("scrap"), at, c, true)
	K.add.call(T530._once("car_lids", _lids), JK.mat("scrap"), at, c2, true)

## the one tipped on top, pressed flat: at = its middle
static func flat_car(K: Dictionary, at: Transform3D, c: Color, c2: Color) -> void:
	var flat := at * Transform3D(Basis.from_scale(Vector3(0.82, 0.46, 0.8)), Vector3.ZERO) * T530._at(Vector3(0, -0.54, 0))
	K.add.call(T530._once("car", _car), JK.mat("scrap"), flat, c, true)
	K.add.call(T530._once("car_lids", _lids), JK.mat("scrap"), flat, c2, true)

static func _along(x: float, keys: Array) -> float:
	for i in keys.size() - 1:
		if x <= keys[i + 1][0]: return lerpf(keys[i][1], keys[i + 1][1], smoothstep(0.0, 1.0, inverse_lerp(keys[i][0], keys[i + 1][0], x)))
	return keys[-1][1]

static func _wide(x: float) -> float:
	return _along(x, [[-1.15, 0.52], [-0.95, 0.595], [0.8, 0.605], [1.15, 0.5]])

static func _car() -> Mesh:
	var xs := [-1.151, -1.15, -1.12, -1.05, -0.95, -0.84, -0.72, -0.58, -0.42, -0.25, -0.08, 0.1, 0.27, 0.42, 0.5, 0.6, 0.72, 0.84, 0.95, 1.05, 1.12, 1.15, 1.151]
	var n := 36
	var body := func(x: float, i: int) -> Vector3:
		var a := TAU * (i + 0.5) / n; var ca := cos(a); var sa := sin(a)
		var end := 0.0 if absf(x) > 1.1505 else (0.93 if absf(x) > 1.149 else (0.98 if absf(x) > 1.11 else 1.0))
		var top := _along(x, [[-1.15, 0.5], [-0.95, 0.61], [-0.7, 0.655], [0.42, 0.665], [0.65, 0.6], [1.0, 0.54], [1.15, 0.44]])
		var h := (top - 0.12) * 0.5
		var y := signf(ca) * pow(absf(ca), 0.4) * h * end
		var z := signf(sa) * pow(absf(sa), 0.34) * _wide(x) * end
		var up := maxf(ca, 0.0)
		y -= up * end * (0.045 * exp(-pow((x + 0.86) / 0.16, 2.0) - pow((z - 0.2) / 0.3, 2.0)) + 0.012 * sin(x * 13.0 + z * 6.0))          # a dented boot
		z -= signf(sa) * end * absf(sa) * (0.05 * exp(-pow((x + 0.15) / 0.17, 2.0) - pow((y + 0.02) / 0.13, 2.0)) if sa > 0.0 else 0.0)       # and door
		var nose := 0.09 * exp(-pow((z + 0.35) / 0.25, 2.0)) * smoothstep(0.75, 1.15, x)                                                   # one corner pushed in
		var line := 0.012 * exp(-pow((y - 0.09) / 0.02, 2.0)) * end * smoothstep(0.75, 0.95, absf(sa))                                         # a crease along the side
		return Vector3(x - nose, 0.12 + h + y, z + signf(sa) * line)
	var p := [[Bags._skin(body, xs, n), T530._at(), func(q: Vector3) -> float: return 0.7 + 0.3 * smoothstep(0.1, 0.35, q.y), Vector2(0.25, 0.45)],
		[_glass(), T530._at(), 0.07]]
	# the pillars: bent where the roof came down
	for s in [-1.0, 1.0]:
		var low := 0.0 if s > 0.0 else 0.07
		for e in [[Vector3(0.43, 0.63, s * 0.55), Vector3(0.35, 0.79, s * 0.51), Vector3(0.24, 0.955 - low, s * 0.445)], [Vector3(-0.17, 0.63, s * 0.56), Vector3(-0.155, 0.8, s * 0.51), Vector3(-0.17, 0.955 - low, s * 0.45)],
			[Vector3(-0.72, 0.62, s * 0.55), Vector3(-0.66, 0.78, s * 0.505), Vector3(-0.54, 0.955 - low, s * 0.445)]]:
			p.append([Look501._wire("y_pillar%s%s" % [s, e[0].x], e, 0.021), T530._at(), 0.9, WORN])
		for x in [-0.73, -0.17, 0.4]: p.append([T530._bx(0.012, 0.36, 0.012), T530._at(Vector3(x, 0.44, s * (_wide(x) - 0.001))), 0.08, HOLLOW])     # door seams
		p.append([T530._bx(1.13, 0.012, 0.012), T530._at(Vector3(-0.165, 0.26, s * 0.6)), 0.08, HOLLOW])
		for x in [-0.3, 0.27]: p.append([T530._soft(Vector3(0.05, 0.011, 0.012), 0.006), T530._at(Vector3(x, 0.54, s * 0.612)), 0.35, WORN])     # handles
		for x in [-0.78, 0.78]:                         # wheel arches, dark inside
			p.append([T530._sheet(func(u: float, v: float) -> Vector3: return Vector3(u * 0.35, lerpf(-0.1, 0.35 * sqrt(1.0 - minf(1.0, u * u)), v * 0.5 + 0.5), 0), 12, 1), T530._at(Vector3(x, 0.27, s * 0.612)), 0.03])
			var arc := []
			for k in 11: var a := PI * k / 10.0; arc.append(Vector3(cos(a) * 0.4, sin(a) * 0.37, 0))
			p.append([Look501._wire("y_arch", arc, 0.022), T530._at(Vector3(x, 0.27, s * 0.605)), 0.9, WORN])
		p.append([_lamp(), T530._at(Vector3(1.135 - (0.09 if s < 0.0 else 0.0), 0.4, s * 0.36), Vector3(0, 0, -PI / 2)), 0.5, WORN])
		p.append([_lens(), T530._at(Vector3(1.135 - (0.09 if s < 0.0 else 0.0), 0.4, s * 0.36), Vector3(0, 0, -PI / 2)), Color(1.3, 1.25, 1.1) if s > 0.0 else Color(0.1, 0.1, 0.1)])       # one of them is out
		p.append([T530._soft(Vector3(0.012, 0.05, 0.08), 0.008), T530._at(Vector3(-1.15, 0.42, s * 0.36)), Color(0.9, 0.12, 0.1)])
	for k in 4: p.append([T530._bx(0.012, 0.018, 0.42), T530._at(Vector3(1.142 - 0.02, 0.33 + k * 0.042, 0.02), Vector3(0, 0.08, 0)), 0.12, HOLLOW])
	p.append([Look501._wire("y_bumper", [Vector3(0.96, 0.25, -0.6), Vector3(1.06, 0.25, -0.5), Vector3(1.09, 0.24, -0.28), Vector3(1.17, 0.23, 0.0), Vector3(1.2, 0.23, 0.35), Vector3(1.15, 0.23, 0.55), Vector3(1.0, 0.23, 0.63)], 0.042), T530._at(), 0.45, WORN])
	p.append([Look501._wire("y_bumper_b", [Vector3(-1.0, 0.26, -0.63), Vector3(-1.15, 0.25, -0.54), Vector3(-1.19, 0.22, -0.2), Vector3(-1.2, 0.17, 0.2), Vector3(-1.21, 0.1, 0.5)], 0.04), T530._at(), 0.45, WORN])
	return T530._join(p)

static func _lamp() -> Mesh:
	return Look501._lathe("y_lamp", [0.075, -0.05, 0.088, 0.0, 0.088, 0.018, 0.072, 0.022, 0.07, 0.01], 16)

static func _lens() -> Mesh:
	return Look501._lathe("y_lens", [0.071, 0.008, 0.045, 0.018, 0.0, 0.022], 16)

## the dark inside of the cabin, seen through the windows
static func _glass() -> Mesh:
	var side := func(a: Vector3, b: Vector3, a1: Vector3, b1: Vector3) -> Array:
		return [T530._sheet(func(u: float, v: float) -> Vector3: return a.lerp(b, u * 0.5 + 0.5).lerp(a1.lerp(b1, u * 0.5 + 0.5), v * 0.5 + 0.5), 1, 1), T530._at(), 1.0]
	var lo := [Vector3(-0.7, 0.6, 0.54), Vector3(0.42, 0.6, 0.54), Vector3(0.42, 0.6, -0.54), Vector3(-0.7, 0.6, -0.54)]
	var hi := [Vector3(-0.52, 0.95, 0.44), Vector3(0.22, 0.95, 0.44), Vector3(0.22, 0.88, -0.44), Vector3(-0.52, 0.88, -0.44)]
	var p := []
	for i in 4: p.append(side.call(lo[i], lo[(i + 1) % 4], hi[i], hi[(i + 1) % 4]))
	return T530._join(p)

## the caved-in roof and the bonnet, sprung open over the engine
static func _lids() -> Mesh:
	var roof := func(u: float, v: float) -> Vector3:
		var x := -0.155 + u * (0.43 - 0.02 * v * v); var z := -v * (0.49 - 0.02 * u * u)
		var y := 0.985 + 0.03 * (1.0 - u * u) * (1.0 - v * v) - 0.035 * (v + 1.0) - 0.13 * exp(-pow((u - 0.1) / 0.5, 2.0) - pow((v - 0.15) / 0.45, 2.0)) + 0.012 * sin(u * 6.0 + v * 4.0)
		return Vector3(x, y - 0.03 * smoothstep(0.85, 1.0, maxf(absf(u), absf(v))), z)
	var hood := func(u: float, v: float) -> Vector3:
		var t := u * 0.5 + 0.5
		return Vector3(0.5 + t * 0.66 - 0.05 * v * t, 0.67 + t * 0.3 + 0.07 * sin(t * PI) - 0.05 * v * t * t + 0.02 * sin(v * 5.0 + t * 7.0) * t, -v * (0.53 - 0.06 * t))
	return T530._join([[T530._sheet(roof, 14, 12), T530._at(), 1.0, Vector2(0.25, 0.5)], [T530._sheet(hood, 10, 10), T530._at(), 1.0, Vector2(0.25, 0.5)],
		[T530._soft(Vector3(0.2, 0.07, 0.24), 0.02), T530._at(Vector3(0.82, 0.61, 0.0)), 0.25, WORN],
		[Look501._lathe("y_filter", [0.0, 0.0, 0.12, 0.0, 0.13, 0.01, 0.13, 0.05, 0.12, 0.06, 0.03, 0.065, 0.02, 0.085, 0.0, 0.085], 16), T530._at(Vector3(0.78, 0.67, 0.04)), 0.4, WORN]])

# ------------------------------------------------------------------ the striped masts
static func mast(K: Dictionary, T: Transform3D, hgt: float) -> void:
	K.add.call(T530._once("mast%.1f" % hgt, _mast.bind(hgt)), K.metal, T, Color(0.34, 0.34, 0.37), true)
	var y := 2.0; var k := 0
	while y < hgt - 0.5:
		K.add.call(T530._once("collar", _collar), K.tint, T * T530._at(Vector3(0, y + 0.2, 0)), Color(0.95, 0.74, 0.16) if k % 2 == 0 else Color(0.12, 0.12, 0.13))
		y += 0.4; k += 1
	K.add.call(T530._once("mast_chain", _chain), K.metal, T * T530._at(Vector3(1.35, hgt - 0.55, 0)), Color(0.24, 0.23, 0.23))
	K.add.call(T530._once("pennant", _pennant), K.tint, T * T530._at(Vector3(-0.55, hgt - 0.9, 0), Vector3(0, 0, 0.1)))

static func _mast(hgt: float) -> Mesh:
	var up := (hgt - 1.9) * 0.5; var long := hgt * 0.25
	var p := [[T530._soft(Vector3(0.13, up, 0.13), 0.02), T530._at(Vector3(0, 1.9 + up, 0)), 1.0],
		[T530._soft(Vector3(0.24, 0.02, 0.24), 0.008), T530._at(Vector3(0, 1.93, 0)), 0.9],
		[T530._soft(Vector3(0.8, 0.07, 0.07), 0.015), T530._at(Vector3(0.7, hgt - 0.5, 0)), 1.0],
		[T530._bx(0.36, 0.34, 0.016), T530._at(Vector3(0.05, hgt - 0.5, 0.139)), 0.85],
		[Look501._wire("y_strut", [Vector3(0, -0.5, 0), Vector3(0.0, -0.5, 0.001), Vector3(0.55, 0.0, 0)], 0.022), T530._at(Vector3(0.12, hgt - 0.56, 0)), 0.9],
		[Look501._wire("y_gaff", [Vector3(0, 0, 0), Vector3(-0.5, -0.05, 0), Vector3(-1.02, -0.1, 0)], 0.018), T530._at(Vector3(-0.04, hgt - 0.55, 0)), 0.9]]
	for x in [-0.09, 0.19]:
		for y in [-0.13, 0.13]: p.append([T530._bolt(), T530._at(Vector3(x, hgt - 0.5 + y, 0.147), Vector3(PI / 2, 0, 0)), 0.8])
	for x in [-0.19, 0.19]:
		for z in [-0.19, 0.19]: p.append([T530._bolt(), T530._at(Vector3(x, 1.95, z)), 0.8])
	for s in [-0.5, 0.5]:                              # braces: two flanges at a right angle
		var t := T530._at(Vector3(s, hgt * 0.6, 0.1), Vector3(0, 0, -s * 0.22))
		p.append([T530._bx(0.1, long * 2.0, 0.018), t * T530._at(Vector3(0, 0, 0.041)), 0.9])
		p.append([T530._bx(0.018, long * 2.0, 0.09), t * T530._at(Vector3(-signf(s) * 0.041, 0, -0.005)), 0.8])
		for y in [-1.0, 0.0, 1.0]: p.append([T530._bolt(), t * T530._at(Vector3(0.012, y * (long - 0.12), 0.05), Vector3(PI / 2, 0, 0)), 0.8])
		for y in [-1.0, 1.0]:                          # tied to the column: they hung in the air beside it
			var x: float = s + signf(s) * sin(0.11) * y * (long - 0.12)
			p.append([T530._bx(absf(x), 0.05, 0.02), T530._at(Vector3(x * 0.5, hgt * 0.6 + y * (long - 0.12) * cos(0.11), 0.142)), 0.85])
	return T530._join(p)

static func _collar() -> Mesh:
	var p := [[T530._soft(Vector3(0.15, 0.18, 0.15), 0.014), T530._at(), func(q: Vector3) -> float: return 0.86 + 0.14 * smoothstep(-0.18, 0.1, q.y)]]
	for k in 4:
		var b := T530._at(Vector3.ZERO, Vector3(0, k * PI / 2, 0))
		for x in [-0.1, 0.1]: p.append([T530._bolt(), b * T530._at(Vector3(x, 0, 0.15), Vector3(PI / 2, 0, 0)), 0.35])
	return T530._join(p)

static func _chain() -> Mesh:
	var link := TorusMesh.new(); link.inner_radius = 0.018; link.outer_radius = 0.042; link.rings = 10; link.ring_segments = 5
	var p := []
	for k in 13: p.append([link, Transform3D(Basis(Vector3.UP, PI / 2 * (k % 2)) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.8, 1, 1.25)), Vector3(0, -0.04 - k * 0.075, 0)), 1.0])
	return T530._join(p)

## a torn cloth: gold band along the top, red below, the free end in rags
static func _pennant() -> Mesh:
	var cloth := func(v0: float, v1: float) -> Mesh:
		return T530._sheet(func(u: float, v: float) -> Vector3:
			var y := lerpf(v0, v1, v * 0.5 + 0.5); var out := (1.0 - u) * 0.5                       # 0 at the mast, 1 at the free end
			var low := clampf((0.3 - y) / 0.55, 0.0, 1.0)
			var rag := (0.09 * absf(sin(y * 19.0 + 0.6)) + 0.05 * sin(y * 41.0)) * smoothstep(0.6, 1.0, out)
			var hem := 0.06 * absf(sin(u * 9.0)) * smoothstep(0.75, 1.0, low) * out
			return Vector3(u * 0.5 + rag, y + hem - 0.03 * out * low, (0.05 * sin(out * 8.0 + low * 1.5) + 0.02 * sin(out * 17.0 - low * 3.0)) * smoothstep(0.0, 0.3, out) * (0.35 + 0.65 * low)), 22, 10 if v1 < 0.29 else 3)
	return T530._join([[cloth.call(-0.25, 0.27), T530._at(), Color(0.82, 0.3, 0.2)], [cloth.call(0.27, 0.4), T530._at(), Color(0.95, 0.8, 0.3)]])
