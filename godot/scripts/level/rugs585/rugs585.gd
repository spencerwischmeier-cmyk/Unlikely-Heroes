extends RefCounted
## rugs585: the rest of the Market Terrace's props hold up close (PC tier only; `--no-rugs585` = as before): the leaning rug
## rolls, the covered pile, the twin lamp posts, the two barrels and the handcart's wheels. Rolls and poles had eight to
## twelve sides; ties, collars, barrel hoops and wheel rims were built standing across their part instead of round it.
## Those parts are drawn from scratch, so it looks the same with or without hoop502. Fruit, crates and boards stay.
## The kit loader (market_look.gd) calls dress() once per model.
const T := preload("res://scripts/level/tall532/tall532.gd")
const V := preload("res://scripts/level/volt558/volt558.gd")
const C := preload("res://scripts/level/cart578/cart578.gd")
const Device := preload("res://scripts/device.gd")
const SIDE := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))       # a lathe's y runs along +x

static var ON := not OS.get_cmdline_user_args().has("--no-rugs585")

static func dress(path: String, mesh: Mesh) -> Mesh:
	if not ON or mesh == null or Device.tier() != "pc" or Device.lite(): return mesh
	if not path.get_file().get_basename() in ["mk_rug_rolls", "mk_tarp_pile", "mk_lamp_post", "mk_barrels", "mk_handcart"]: return mesh
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("rugs585 " + path, func() -> Mesh: return _dress614(path, mesh), preload("res://scripts/level/load614/load614_mesh.gd").mats(mesh))   # load614: kept on disk
static func _dress614(path: String, mesh: Mesh) -> Mesh:
	var make: Callable
	match path.get_file().get_basename():
		"mk_rug_rolls": make = _rugs
		"mk_tarp_pile": make = _tarp
		"mk_lamp_post": make = _lamp
		"mk_barrels": make = _barrels
		"mk_handcart": make = _cart
		_: return mesh
	var b := T.Build.new(mesh)
	make.call(b)
	var box := mesh.get_aabb()                                                                       # the loader sizes colliders from the mesh: hold the old outline
	for i in 8: b.vert(0, box.get_endpoint(i), Vector3.UP)
	return b.done()

static func _at(x: float, y: float, z: float, turn := Basis.IDENTITY) -> Transform3D: return Transform3D(turn, Vector3(x, y, z))

static func _rugs(b: T.Build) -> void:
	for s in 6: b.clear(s)
	#               rug, tie, x, y, length, lean
	for r: Array in [[0, 1, -0.8, 0.9, 1.7, 0.2], [2, 3, -0.42, 1.0, 1.9, 0.1], [1, 4, -0.04, 1.1, 2.1, 0.0], [3, 5, 0.34, 0.9, 1.7, -0.1], [4, 0, 0.72, 1.0, 1.9, -0.2]]:
		_roll(b, r[0], r[1], _at(r[2], r[3], -0.1, Basis(Vector3.BACK, -r[5])), 0.13, r[4], r[2] * 9.0)
	_roll(b, 3, 5, _at(-0.2, 0.14, 0.45, SIDE), 0.14, 1.9, 1.0)
	var top: Array = [[4, 0, Vector3(-0.08, 0.4, 0.73), 0.3], [5, 2, Vector3(0.04, 0.38, 0.45), 0.6]]
	for r: Array in top: _roll(b, r[0], r[1], Transform3D(Basis(Vector3.UP, r[3]) * SIDE, r[2]), 0.14, 1.9, r[3] * 7.0)

## a rolled rug along the frame's y: a little uneven, its last lap showing as a step, the coil at both ends, two ties
static func _roll(b: T.Build, s: int, tie: int, f: Transform3D, r: float, l: float, seed_: float) -> void:
	C._skin(b, s, 26, 7, func(u: float, v: float) -> Vector3:
		var a := u * TAU; var y := (v - 0.5) * l
		var rr := r * (0.985 - 0.045 * (1.0 - u)) if u < 0.9999 else r * 0.94                      # the lap: the last turn lies on the one below
		rr -= 0.012 * exp(-pow((absf(y) - l * 0.28) / 0.05, 2.0))                                  # pinched where it is tied
		return f * Vector3(cos(a + seed_) * rr, y, sin(a + seed_) * rr))
	for e: float in [-1.0, 1.0]:
		b.lathe(s, [Vector2(r * 0.95, e * (l * 0.5 - 0.004)), Vector2(0.0, e * (l * 0.5 - 0.014))] if e > 0.0 else [Vector2(0.0, -l * 0.5 + 0.014), Vector2(r * 0.95, -l * 0.5 + 0.004)], 24, f)
		var coil: Array = []
		for i in 29:
			var q := i / 28.0; var a := seed_ + q * TAU * 2.5; var rr := lerpf(0.018, r * 0.9, q)
			coil.append(f * Vector3(cos(a) * rr, e * (l * 0.5 - 0.006), sin(a) * rr))
		if e > 0.0 or f.basis.y.y < 0.5: V._tube(b, s, coil, 0.0095, 4)
		for k: float in [-0.012, 0.012]:
			var ring: Array = []
			for i in 19: ring.append(f * Vector3(cos(i * TAU / 18) * (r * 0.965 - 0.004), e * l * 0.28 + k, sin(i * TAU / 18) * (r * 0.965 - 0.004)))
			V._tube(b, tie, ring, 0.009, 5)
		V._ball(b, tie, f * Vector3(0, e * l * 0.28, r), 0.018)

static func _boxes_height(x: float, z: float) -> float:
	var sum := 0.0
	for q: Array in [[-0.45, 0.0, 0.0, 0.36, 0.63], [0.4, 0.1, 0.2, 0.335, 0.59], [0.0, -0.1, 0.4, 0.285, 1.12]]:
		var p := Vector2(x - q[0], z - q[1]).rotated(q[2])
		var in_: float = q[3] - 0.09
		var d := Vector2(maxf(absf(p.x) - in_, 0.0), maxf(absf(p.y) - in_, 0.0)).length() - 0.09
		sum += pow(q[4] * (1.0 - smoothstep(-0.02, 0.42, d)) + 0.02, 5.0)
	return pow(sum, 0.2)

## the sheet drawn over the boxes: their corners show, folds run down to the hem, two ropes hold it
static func _tarp(b: T.Build) -> void:
	const SHEET := 1; const WOOD := 2
	b.clear(SHEET)
	var lie := func(x: float, z: float) -> Vector3:
		var h := _boxes_height(x, z); var a := atan2(z, x); var low := 1.0 - smoothstep(0.03, 0.75, h)
		var hem := maxf(absf(x) / 1.1, absf(z) / 0.85)
		h += (0.03 * sin(a * 13.0 + 0.6) + 0.018 * sin(a * 23.0 + 2.0)) * low * smoothstep(0.3, 0.7, hem) * (0.4 + 0.6 * smoothstep(0.0, 0.2, h))
		return Vector3(x, maxf(h, 0.016) + 0.012 * smoothstep(0.93, 1.0, hem) * absf(sin(a * 9.0)), z)
	C._skin(b, SHEET, 48, 38, func(u: float, v: float) -> Vector3: return lie.call(lerpf(1.1, -1.1, u), lerpf(-0.85, 0.85, v)))
	for x: float in [-0.5, 0.42]:
		var pts: Array = []
		for i in 29:
			var z := lerpf(-0.84, 0.84, i / 28.0); pts.append(lie.call(x + 0.05 * sin(i * 0.4), z) + Vector3(0, 0.008, 0))
		V._rope(b, WOOD, pts, 0.011)
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for z: float in [-0.8, 0.8]:                                                               # eyelets along the hem
			var p: Vector3 = lie.call(x, z); var ring: Array = []
			for i in 11: ring.append(p + Vector3(cos(i * TAU / 10) * 0.022, 0.006, sin(i * TAU / 10) * 0.022))
			V._tube(b, WOOD, ring, 0.006, 5)

static func _lamp(b: T.Build) -> void:
	const IRON := 0; const BRASS := 1; const GLOW := 2
	for s in 3: b.clear(s)
	b.lathe(IRON, [Vector2(0.197, 0.0), Vector2(0.197, 0.08), Vector2(0.18, 0.1), Vector2(0.15, 0.115), Vector2(0.14, 0.18), Vector2(0.1, 0.24), Vector2(0.075, 0.3), Vector2(0.06, 0.36), Vector2(0.057, 1.0), Vector2(0.044, 3.72)], 28)
	for i in 6: b.bolt(BRASS, Vector3(sin(i * TAU / 6) * 0.165, 0.104, cos(i * TAU / 6) * 0.165), Vector3.UP, 0.013)
	for y: float in [0.4, 1.0, 3.3]: V._turned(b, BRASS, [Vector2(0.046, y - 0.03), Vector2(0.066, y - 0.024), Vector2(0.068, y - 0.014), Vector2(0.082, y), Vector2(0.068, y + 0.014), Vector2(0.066, y + 0.024), Vector2(0.046, y + 0.03)], 24)
	V._tube(b, IRON, [Vector3(-0.6, 3.5, 0), Vector3(0.6, 3.5, 0)], 0.022, 14)
	V._turned(b, BRASS, [Vector2(0.044, 3.7), Vector2(0.056, 3.71), Vector2(0.034, 3.725), Vector2(0.058, 3.75), Vector2(0.07, 3.78), Vector2(0.058, 3.815), Vector2(0.03, 3.837), Vector2(0.0, 3.85)], 22)
	for x: float in [-1.0, 1.0]:
		V._ball(b, BRASS, Vector3(x * 0.61, 3.5, 0), 0.031)
		var brace: Array = []                                                                      # a curled brace under the arm
		for i in 9: brace.append(Vector3(x * (0.05 + 0.28 * (1.0 - cos(i * PI / 16.0))), 3.21 + 0.27 * sin(i * PI / 16.0), 0))
		V._tube(b, IRON, brace, 0.012, 10)
		var curl: Array = []
		for i in 17:
			var a := -0.6 + i * 0.42; var r := 0.05 - i * 0.0024
			curl.append(Vector3(x * (0.2 + cos(a) * r), 3.425 + sin(a) * r, 0))
		V._tube(b, IRON, curl, 0.008, 8)
		var f := _at(x * 0.6, 0, 0)
		V._tube(b, IRON, [f * Vector3(0, 3.5, 0), f * Vector3(0, 3.36, 0)], 0.009, 10)
		V._turned(b, BRASS, preload("res://scripts/level/g932/g932.gd").up([Vector2(0.0, 3.37), Vector2(0.02, 3.365), Vector2(0.03, 3.345), Vector2(0.07, 3.325), Vector2(0.115, 3.295), Vector2(0.14, 3.262), Vector2(0.14, 3.25), Vector2(0.12, 3.24), Vector2(0.0, 3.24)]), 26, f)   # g932
		b.lathe(GLOW, [Vector2(0.0, 2.912), Vector2(0.092, 2.912), Vector2(0.1, 2.95), Vector2(0.1, 3.19), Vector2(0.092, 3.24)], 24, f)
		b.lathe(BRASS, [Vector2(0.0, 2.84), Vector2(0.02, 2.845), Vector2(0.05, 2.862), Vector2(0.12, 2.87), Vector2(0.12, 2.905), Vector2(0.105, 2.915), Vector2(0.0, 2.915)], 24, f)
		for i in 6:
			var d := Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6)) * 0.111
			V._tube(b, BRASS, [f * (d + Vector3(0, 2.89, 0)), f * (d + Vector3(0, 3.25, 0))], 0.008, 8)
		for y: float in [2.99, 3.14]: b.lathe(BRASS, [Vector2(0.1, y - 0.006), Vector2(0.116, y - 0.006), Vector2(0.116, y + 0.006), Vector2(0.1, y + 0.006)], 24, f)

static func _barrels(b: T.Build) -> void:
	const WOOD := 0; const IRON := 1; const LID := 4
	b.clear(WOOD); b.clear(IRON)
	b.keep(LID, func(p: Vector3) -> bool: return p.x < 0.0)
	var wide := func(y: float) -> float: return 0.265 + 0.06 * (1.0 - pow(y / 0.42 - 1.0, 2.0))
	for x: float in [-0.36, 0.36]:
		C._skin(b, WOOD, 72, 12, func(u: float, v: float) -> Vector3:                                # eighteen staves with a groove between each
			var a := u * TAU; var y := v * 0.84; var r: float = wide.call(y)
			if posmod(roundi(u * 72.0), 4) == 0: r -= 0.006
			return Vector3(x + sin(a) * r, y, cos(a) * r))
		b.lathe(WOOD, [Vector2(0.263, 0.84), Vector2(0.24, 0.84), Vector2(0.24, 0.7)], 36, _at(x, 0, 0))
		for y: float in [0.055, 0.235, 0.605, 0.785]:
			var lo: float = wide.call(y - 0.022); var hi: float = wide.call(y + 0.022)
			b.lathe(IRON, [Vector2(lo, y - 0.022), Vector2(lo + 0.006, y - 0.022), Vector2(hi + 0.006, y + 0.022), Vector2(hi, y + 0.022)], 40, _at(x, 0, 0))
			for k: float in [0.4, 0.5]: b.bolt(IRON, Vector3(x + sin(k + x * 3.0) * (lo + 0.004), y, cos(k + x * 3.0) * (lo + 0.004)), Vector3(sin(k + x * 3.0), 0, cos(k + x * 3.0)), 0.009)
	for i in 5:                                                                                      # the closed one: a lid of five boards and a cross piece
		var z := -0.18 + i * 0.09; var w := 2.0 * sqrt(0.0576 - pow(absf(z) + 0.045, 2.0)) if absf(z) < 0.15 else 0.12
		b.box(LID, Vector3(0.36, 0.822, z), Vector3(w, 0.02, 0.086))
	b.lathe(LID, [Vector2(0.241, 0.812), Vector2(0.0, 0.812)], 30, _at(0.36, 0, 0))
	b.box(LID, Vector3(0.36, 0.838, 0), Vector3(0.05, 0.016, 0.4))
	b.clear(5)                                                                                       # the catch cup under the tap
	b.lathe(5, [Vector2(0.0, 0.003), Vector2(0.055, 0.003), Vector2(0.06, 0.01), Vector2(0.07, 0.112), Vector2(0.067, 0.117), Vector2(0.063, 0.11), Vector2(0.054, 0.018), Vector2(0.0, 0.016)], 22, _at(-0.62, 0, 0.2))
	b.lathe(LID, [Vector2(0.03, 0.83), Vector2(0.026, 0.862), Vector2(0.0, 0.864)], 14, _at(0.46, 0, 0.06))

static func _cart(b: T.Build) -> void:
	const PLANK := 0; const DARK := 2; const IRON := 3
	b.keep(PLANK, func(p: Vector3) -> bool: return absf(p.x) < 0.63); b.keep(DARK, func(p: Vector3) -> bool:                                                         # (the old rims stood across the axle)
		var d := Vector2(absf(p.x) - 0.68, p.y - 0.48).length()
		return absf(p.x) < 0.62 and not (absf(p.z - 0.15) < 0.06 and d > 0.4 and d < 0.54) and not (absf(p.z - 0.15) < 0.1 and p.y < 0.6 and absf(p.x) > 0.1))
	b.clear(IRON)
	for x: float in [-0.68, 0.68]:
		var f := _at(x, 0.48, 0.15, SIDE)
		V._turned(b, DARK, [Vector2(0.4, -0.022), Vector2(0.425, -0.032), Vector2(0.48, -0.032), Vector2(0.494, -0.024), Vector2(0.494, 0.024), Vector2(0.48, 0.032), Vector2(0.425, 0.032), Vector2(0.4, 0.022), Vector2(0.4, -0.022)], 48, f)
		b.lathe(IRON, [Vector2(0.49, -0.026), Vector2(0.509, -0.026), Vector2(0.511, -0.02), Vector2(0.511, 0.02), Vector2(0.509, 0.026), Vector2(0.49, 0.026)], 48, f)
		V._turned(b, DARK, [Vector2(0.0, -0.085), Vector2(0.045, -0.085), Vector2(0.055, -0.07), Vector2(0.06, -0.045), Vector2(0.09, -0.03), Vector2(0.09, 0.03), Vector2(0.06, 0.045), Vector2(0.055, 0.07), Vector2(0.045, 0.085), Vector2(0.0, 0.085)], 24, f)
		for k: float in [-0.062, 0.062]: b.lathe(IRON, [Vector2(0.05, k - 0.01), Vector2(0.062, k - 0.01), Vector2(0.062, k + 0.01), Vector2(0.05, k + 0.01)], 24, f)
		for i in 12:
			var d := Basis(Vector3.RIGHT, i * TAU / 12.0) * Vector3.UP; var t := Transform3D(Basis(Quaternion(Vector3.UP, d)) if d.y > -0.999 else Basis(Vector3.RIGHT, PI), f.origin)
			V._turned(b, PLANK, [Vector2(0.02, 0.08), Vector2(0.023, 0.13), Vector2(0.016, 0.2), Vector2(0.019, 0.33), Vector2(0.017, 0.41)], 10, t)
			b.bolt(IRON, f.origin + d * 0.508, d, 0.009)
		b.bolt(IRON, f.origin + Vector3(signf(x) * 0.09, 0, 0), Vector3(signf(x), 0, 0), 0.026)
	V._tube(b, IRON, [Vector3(-0.77, 0.48, 0.15), Vector3(0.77, 0.48, 0.15)], 0.02, 12)
	for x: float in [-0.45, 0.45]: b.box(DARK, Vector3(x, 0.54, 0.15), Vector3(0.07, 0.12, 0.16))      # the axle's blocks under the bed
