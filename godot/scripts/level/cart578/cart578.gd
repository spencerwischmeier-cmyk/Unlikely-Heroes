extends RefCounted
## cart578: the Market Terrace's loose things hold up close (PC tier only; `--no-cart578` = as before): the cargo trike, the
## hover barrow, stools and tables, parasols, clay jars, and grain and spice sacks. Jars, sacks and wheels were eight- to
## twelve-sided with solid discs for spokes, seats plain slabs, parasols flat cones. Same outer sizes, places and materials.
## The parts it rebuilds are drawn from scratch, so it looks the same with or without hoop502 (which turns the jars' bands
## and the sacks' rims the right way round). The kit loader (routes_look.gd) calls dress() once per model.
const T := preload("res://scripts/level/tall532/tall532.gd")
const V := preload("res://scripts/level/volt558/volt558.gd")
const Device := preload("res://scripts/device.gd")
const SIDE := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))       # a lathe's y runs along +x
const FRONT := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))      # a lathe's y runs out along +z

static var ON := not OS.get_cmdline_user_args().has("--no-cart578")

static func dress(path: String, mesh: Mesh) -> Mesh:
	if not ON or mesh == null or Device.tier() != "pc" or Device.lite(): return mesh
	var make: Callable
	match path.get_file().get_basename():
		"mk_cargo_trike": make = _trike
		"mk_hover_barrow": make = _barrow
		"mk_stools": make = _stools
		"mk_parasol_red", "mk_parasol_teal": make = _parasol
		"mk_jars": make = _jars
		"mk_sacks": make = _sacks
		"mk_spice_sacks": make = _spice
		_: return mesh
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("cart578 " + path, func() -> Mesh: var b := T.Build.new(mesh); make.call(b); return b.done(), preload("res://scripts/level/load614/load614_mesh.gd").mats(mesh))   # load614: kept on disk

static func _at(x: float, y: float, z: float, turn := Basis.IDENTITY) -> Transform3D: return Transform3D(turn, Vector3(x, y, z))

static func _trike(b: T.Build) -> void:
	const CREAM := 1; const RUBBER := 5; const HUB := 6; const DARK := 7; const SEAT := 8; const CHROME := 9; const GLOW := 10
	for s in [RUBBER, HUB, SEAT, CHROME, GLOW]: b.clear(s)
	for w: Array in [[-0.62, 0.3, -0.55, 0.3, 0.07], [0.62, 0.3, -0.55, 0.3, 0.07], [0.0, 0.32, 1.3, 0.32, 0.06]]:
		var f := _at(w[0], w[1], w[2], SIDE); var r: float = w[3]; var h: float = w[4]
		V._turned(b, RUBBER, [Vector2(r - 0.13, -h * 0.55), Vector2(r - 0.1, -h * 0.95), Vector2(r - 0.05, -h), Vector2(r - 0.018, -h * 0.82), Vector2(r - 0.004, -h * 0.5), Vector2(r, 0.0), Vector2(r - 0.004, h * 0.5), Vector2(r - 0.018, h * 0.82), Vector2(r - 0.05, h), Vector2(r - 0.1, h * 0.95), Vector2(r - 0.13, h * 0.55)], 32, f)
		for x: float in [-h * 0.5, 0.0, h * 0.5]: b.lathe(DARK, [Vector2(r - 0.006, x - 0.005), Vector2(r + 0.0005, x - 0.004), Vector2(r + 0.0005, x + 0.004), Vector2(r - 0.006, x + 0.005)], 32, f)
		b.lathe(HUB, [Vector2(r - 0.15, -h * 0.5), Vector2(r - 0.12, -h * 0.62), Vector2(r - 0.12, -h * 0.55), Vector2(r - 0.13, -h * 0.3), Vector2(r - 0.13, h * 0.3), Vector2(r - 0.12, h * 0.55), Vector2(r - 0.12, h * 0.62), Vector2(r - 0.15, h * 0.5), Vector2(r - 0.15, -h * 0.5)], 32, f)
		V._turned(b, HUB, [Vector2(0.0, -h - 0.01), Vector2(0.025, -h - 0.006), Vector2(0.04, -h * 0.7), Vector2(0.03, -h * 0.4), Vector2(0.03, h * 0.4), Vector2(0.04, h * 0.7), Vector2(0.025, h + 0.006), Vector2(0.0, h + 0.01)], 18, f)
		for i in 12:
			var d := Basis(Vector3.RIGHT, i * TAU / 12.0) * Vector3.UP
			_rod(b, HUB, f.origin + d * 0.028 + Vector3((h * 0.6) * (1 if i % 2 == 0 else -1), 0, 0), f.origin + d * (r - 0.145), 0.0055, 6)
	V._tube(b, CHROME, V._smooth([Vector3(-0.32, 1.22, 1.01), Vector3(-0.2, 1.222, 1.02), Vector3(0.0, 1.2, 1.0), Vector3(0.2, 1.222, 1.02), Vector3(0.32, 1.22, 1.01)], 4), 0.017, 10)
	for s: float in [-1.0, 1.0]:
		V._tube(b, RUBBER, [Vector3(s * 0.3, 1.22, 1.022), Vector3(s * 0.418, 1.22, 0.955)], 0.024, 12)
		V._ball(b, RUBBER, Vector3(s * 0.418, 1.22, 0.955), 0.028)
	b.lathe(CHROME, [Vector2(0.0, 0.01), Vector2(0.06, 0.02), Vector2(0.09, 0.045), Vector2(0.1, 0.07), Vector2(0.1, 0.085), Vector2(0.085, 0.09)], 28, _at(0, 1.05, 1.03, FRONT))
	V._turned(b, GLOW, [Vector2(0.086, 0.088), Vector2(0.07, 0.104), Vector2(0.04, 0.116), Vector2(0.0, 0.12)], 28, _at(0, 1.05, 1.03, FRONT))
	_skin(b, SEAT, 24, 10, func(u: float, v: float) -> Vector3:                                  # a sprung saddle: broad behind, a nose in front
		var a := u * TAU; var o := Vector3(cos(a) * sin(v * PI), -cos(v * PI), sin(a) * sin(v * PI))
		var z := o.z * 0.18; var wide := lerpf(0.14, 0.045, smoothstep(-0.12, 0.12, z))
		return Vector3(o.x * wide, 1.03 + maxf(o.y, -0.45) * 0.04 - 0.012 * (1.0 - smoothstep(0.0, 0.1, absf(z + 0.02))), 0.28 + z), true)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.12, 0.02]:                                                           # corner strips on the box, riveted
			b.box(CREAM, Vector3(x * 0.645, 1.05, z), Vector3(0.022, 0.86, 0.05))
			for i in 5: b.bolt(HUB, Vector3(x * 0.656, 0.7 + i * 0.175, z), Vector3(x, 0, 0), 0.009)
	b.box(DARK, Vector3(0, 1.05, -1.153), Vector3(0.008, 0.78, 0.01))                                # the rear doors: a gap, hinges, a latch
	for x: float in [-1.0, 1.0]:
		for y: float in [0.8, 1.3]: b.box(HUB, Vector3(x * 0.56, y, -1.155), Vector3(0.12, 0.03, 0.012))
	b.box(HUB, Vector3(0.0, 1.05, -1.158), Vector3(0.1, 0.035, 0.016))

static func _barrow(b: T.Build) -> void:
	const PAINT := 0; const IRON := 1; const CHROME := 4; const MELON := 6; const PALE := 7
	b.keep(IRON, func(p: Vector3) -> bool: return p.y > 0.281 or absf(p.x) > 0.7 or absf(p.z) > 1.01)
	for s in [CHROME, MELON, PALE]: b.clear(s)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.8, 0.8]:                                                             # the lifters: a skirted drum with cooling rings
			var prof: Array = [Vector2(0.14, 0.06), Vector2(0.185, 0.066), Vector2(0.2, 0.085), Vector2(0.2, 0.11), Vector2(0.175, 0.125)]
			for i in 3:
				var y := 0.14 + i * 0.035
				prof.append_array([Vector2(0.155, y), Vector2(0.18, y + 0.005), Vector2(0.18, y + 0.016), Vector2(0.155, y + 0.021)])
			prof.append(Vector2(0.155, 0.285))
			b.lathe(IRON, prof, 28, _at(x, 0, z))
	V._tube(b, CHROME, V._smooth([Vector3(-0.7, 0.55, -1.08), Vector3(-0.7, 0.8, -1.14), Vector3(-0.7, 1.0, -1.19), Vector3(-0.64, 1.05, -1.2), Vector3(-0.3, 1.05, -1.2), Vector3(0.3, 1.05, -1.2), Vector3(0.64, 1.05, -1.2), Vector3(0.7, 1.0, -1.19), Vector3(0.7, 0.8, -1.14), Vector3(0.7, 0.55, -1.08)], 4), 0.028, 12)
	V._tube(b, IRON, [Vector3(-0.42, 1.05, -1.2), Vector3(0.42, 1.05, -1.2)], 0.033, 14)
	b.lathe(CHROME, [Vector2(0.04, 0.51), Vector2(0.04, 0.55), Vector2(0.023, 0.56), Vector2(0.023, 2.19), Vector2(0.0, 2.2)], 16, _at(0.6, 0, 0.95))
	for x: float in [-1.0, 1.0]:
		for i in 6: b.bolt(IRON, Vector3(x * 0.7, 0.42, -0.95 + i * 0.38), Vector3(x, 0, 0), 0.02)
	for i in 9: _melon(b, MELON, Vector3(-0.4 + (i % 3) * 0.4, 0.7, -0.5 + (i / 3) * 0.45), Vector3(0.195, 0.18, 0.235), 0.5 + sin(i * 2.4) * 0.5)
	for p: Vector3 in [Vector3(-0.2, 1.0, -0.25), Vector3(0.6, 1.0, -0.25), Vector3(0.2, 1.0, 0.15)]: _melon(b, PALE, p, Vector3(0.18, 0.17, 0.225), p.x * 1.4)

static func _melon(b: T.Build, s: int, at: Vector3, r: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	_skin(b, s, 20, 10, func(u: float, v: float) -> Vector3:                                      # ten shallow ribs, a dimple at each end
		var a := u * TAU; var w := sin(v * PI); var rib := 1.0 - 0.035 * (0.5 + 0.5 * cos(a * 10.0)) * w
		return at + turn * Vector3(cos(a) * w * r.x * rib, sin(a) * w * r.y * rib, -cos(v * PI) * r.z * (1.0 - 0.06 * (1.0 - w) * (1.0 - w))))

static func _stools(b: T.Build) -> void:
	const PALE := 0; const WOOD := 1; const CLOTH := 2; const BRASS := 3; const TEAL := 4; const WHITE := 5
	for s in 6: b.clear(s)
	for f: Transform3D in [_at(-0.55, 0, 0), Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(0.5, 0.2, 0.3))]:
		b.lathe(PALE, [Vector2(0.0, 0.425), Vector2(0.185, 0.425), Vector2(0.197, 0.435), Vector2(0.2, 0.45), Vector2(0.197, 0.465), Vector2(0.185, 0.475)], 32, f)
		V._turned(b, CLOTH, [Vector2(0.187, 0.472), Vector2(0.192, 0.482), Vector2(0.188, 0.497), Vector2(0.16, 0.507), Vector2(0.08, 0.51), Vector2(0.012, 0.504), Vector2(0.0, 0.502)], 32, f)
		b.lathe(BRASS, [Vector2(0.014, 0.503), Vector2(0.01, 0.509), Vector2(0.0, 0.511)], 10, f)
		for i in 3:
			var d := Vector3(sin(i * TAU / 3.0 + PI / 2), 0, cos(i * TAU / 3.0 + PI / 2))
			_leg(b, WOOD, f * (d * 0.1 + Vector3(0, 0.43, 0)), f * (d * 0.17 + Vector3(0, 0.006, 0)), 0.019)
			var e := Vector3(sin((i + 1) * TAU / 3.0 + PI / 2), 0, cos((i + 1) * TAU / 3.0 + PI / 2))
			_rod(b, WOOD, f * (d * 0.143 + Vector3(0, 0.17, 0)), f * (e * 0.143 + Vector3(0, 0.17, 0)), 0.009, 8)
	var t := _at(0, 0, -0.4)
	b.lathe(WOOD, [Vector2(0.0, 0.48), Vector2(0.33, 0.48), Vector2(0.345, 0.487), Vector2(0.35, 0.5), Vector2(0.345, 0.514), Vector2(0.335, 0.52), Vector2(0.0, 0.52)], 40, t)
	V._turned(b, BRASS, [Vector2(0.2, 0.0), Vector2(0.2, 0.014), Vector2(0.185, 0.024), Vector2(0.1, 0.038), Vector2(0.05, 0.06), Vector2(0.034, 0.1), Vector2(0.03, 0.2), Vector2(0.042, 0.24), Vector2(0.042, 0.255), Vector2(0.03, 0.29), Vector2(0.032, 0.42), Vector2(0.06, 0.465), Vector2(0.1, 0.481)], 28, t)
	var p := _at(0.05, 0.505, -0.4)                                                              # the pot: foot, belly, lid and knob, a spout and a handle
	V._turned(b, TEAL, [Vector2(0.05, 0.0), Vector2(0.052, 0.008), Vector2(0.07, 0.025), Vector2(0.09, 0.055), Vector2(0.092, 0.085), Vector2(0.078, 0.115), Vector2(0.055, 0.135)], 26, p)
	V._turned(b, TEAL, [Vector2(0.06, 0.134), Vector2(0.06, 0.142), Vector2(0.045, 0.155), Vector2(0.015, 0.164), Vector2(0.009, 0.17), Vector2(0.015, 0.177), Vector2(0.012, 0.186), Vector2(0.0, 0.189)], 22, p)
	V._tube(b, TEAL, V._smooth([p * Vector3(0.08, 0.05, 0), p * Vector3(0.105, 0.075, 0), p * Vector3(0.11, 0.115, 0)], 4), 0.013, 10)
	V._tube(b, TEAL, V._smooth([p * Vector3(-0.07, 0.12, 0), p * Vector3(-0.105, 0.11, 0), p * Vector3(-0.108, 0.07, 0), p * Vector3(-0.08, 0.045, 0)], 4), 0.008, 8)
	_cup(b, WHITE, _at(-0.15, 0.52, -0.3)); _cup(b, WHITE, Transform3D(Basis(Vector3.UP, -0.3) * Basis(Vector3.RIGHT, 1.5), Vector3(0.355, 0.034, 0.18)))

static func _cup(b: T.Build, s: int, f: Transform3D) -> void:
	V._turned(b, s, [Vector2(0.0, 0.0), Vector2(0.024, 0.0), Vector2(0.026, 0.005), Vector2(0.036, 0.02), Vector2(0.038, 0.04), Vector2(0.035, 0.041), Vector2(0.032, 0.02), Vector2(0.02, 0.008), Vector2(0.0, 0.006)], 20, f)

## a turned leg: thin at the foot, a bead near the top
static func _leg(b: T.Build, s: int, top: Vector3, foot: Vector3, r: float) -> void:
	var l := top.distance_to(foot)
	V._turned(b, s, [Vector2(0.0, 0.0), Vector2(r * 0.75, 0.0), Vector2(r * 0.8, l * 0.1), Vector2(r, l * 0.45), Vector2(r * 0.8, l * 0.7), Vector2(r * 1.2, l * 0.76), Vector2(r * 0.8, l * 0.82), Vector2(r, l)], 14, Transform3D(Basis(Quaternion(Vector3.UP, (top - foot) / l)), foot))

static func _rod(b: T.Build, s: int, p: Vector3, q: Vector3, r: float, seg: int) -> void:
	var l := p.distance_to(q)
	b.lathe(s, [Vector2(r, 0.0), Vector2(r, l)], seg, Transform3D(Basis(Quaternion(Vector3.UP, (q - p) / l)), p))

static func _parasol(b: T.Build) -> void:
	const WOOD := 0; const IRON := 1; const SHADE := 2; const BRASS := 4
	var first := _first_panel(b, SHADE)                                                          # which way the first coloured panel faces
	for s in 5: b.clear(s)
	b.lathe(WOOD, [Vector2(0.034, 0.1), Vector2(0.034, 1.2)], 18); b.lathe(WOOD, [Vector2(0.028, 1.2), Vector2(0.028, 2.6)], 18)
	b.lathe(BRASS, [Vector2(0.036, 1.14), Vector2(0.041, 1.145), Vector2(0.041, 1.225), Vector2(0.036, 1.23)], 18)
	V._turned(b, IRON, ([Vector2(0.0, 0.0)] if preload("res://scripts/level/g932/g932.gd").ON else []) + [Vector2(0.29, 0.0), Vector2(0.29, 0.045), Vector2(0.27, 0.07), Vector2(0.2, 0.09), Vector2(0.1, 0.1), Vector2(0.06, 0.12)], 32)   # g932: its underside, it lies tipped over
	b.lathe(IRON, [Vector2(0.05, 0.1), Vector2(0.05, 0.26), Vector2(0.036, 0.265)], 18); b.bolt(IRON, Vector3(0, 0.2, 0.05), Vector3.BACK, 0.016)
	b.lathe(WOOD, [Vector2(0.03, 1.86), Vector2(0.055, 1.865), Vector2(0.055, 1.915), Vector2(0.03, 1.92)], 18)
	V._ball(b, BRASS, Vector3(0, 2.65, 0), 0.06)
	b.lathe(BRASS, [Vector2(0.05, 2.555), Vector2(0.075, 2.57), Vector2(0.03, 2.61)], 18)
	const N := 8
	for i in N:
		var a0 := first + (i - 0.5) * TAU / N
		for back in 2:
			_skin(b, SHADE + i % 2, 6, 7, func(u: float, v: float) -> Vector3:
				var a := a0 + u * TAU / N; var belly := sin(u * PI)
				var r: float; var y: float
				if v < 0.78:                                                                      # the shade, drawn tight over its ribs and slack between them
					var t := v / 0.78
					r = lerpf(0.02, 1.515, t) * lerpf(1.0, cos(PI / N) / cos((u - 0.5) * TAU / N), 0.7); y = 2.595 - 0.645 * pow(t, 1.18) - 0.05 * belly * t
				else:                                                                             # the scalloped edge hangs from it
					var t := (v - 0.78) / 0.22
					r = 1.515 * lerpf(1.0, cos(PI / N) / cos((u - 0.5) * TAU / N), 0.7) - 0.01 * t; y = 1.95 - 0.05 * belly - t * (0.07 + 0.06 * belly)
				return Vector3(sin(a) * r, y - back * 0.006, cos(a) * r), back == 0)
		var d := Vector3(sin(a0), 0, cos(a0))
		_rod(b, WOOD, d * 0.03 + Vector3(0, 2.57, 0), d * 1.49 + Vector3(0, 1.93, 0), 0.011, 6)
		_rod(b, WOOD, d * 0.05 + Vector3(0, 1.89, 0), d * 0.75 + Vector3(0, 2.262, 0), 0.009, 6)
		V._ball(b, BRASS, d * 1.505 + Vector3(0, 1.937, 0), 0.014)

static func _first_panel(b: T.Build, s: int) -> float:
	var top := Vector3.ZERO
	for i in range(0, b.x[s].size(), 3):
		var c := (b.v[s][b.x[s][i]] + b.v[s][b.x[s][i + 1]] + b.v[s][b.x[s][i + 2]]) / 3.0
		if Vector2(c.x, c.z).length() > 0.5: top = c; break
	return (floorf(atan2(top.x, top.z) / (TAU / 8.0)) + 0.5) * (TAU / 8.0)                         # the ribs stand on the axes, as before

static func _jars(b: T.Build) -> void:
	const CLAY := 0; const DARK := 1; const TEAL := 2; const CREAM := 3
	for s in 4: b.clear(s)
	_jar(b, CLAY, _at(0, 0, 0), 0.24, 0.78); _jar(b, CLAY, _at(-0.32, 0, 0.25), 0.16, 0.36)
	_jar(b, DARK, _at(0.38, 0, 0.12), 0.2, 0.45); _jar(b, TEAL, _at(0.2, 0, 0.36), 0.14, 0.315)
	for j: Array in [[0.38, 0.12, 0.2, 0.45], [-0.32, 0.25, 0.16, 0.36]]:                            # a painted band round the belly
		b.lathe(CREAM, [Vector2(j[2] * 1.004, j[3] * 0.43), Vector2(j[2] * 1.006, j[3] * 0.5)], 32, _at(j[0], 0, j[1]))
	for s: float in [-1.0, 1.0]:
		V._tube(b, CLAY, V._smooth([Vector3(s * 0.12, 0.69, 0.01), Vector3(s * 0.19, 0.71, 0.03), Vector3(s * 0.225, 0.66, 0.04), Vector3(s * 0.2, 0.57, 0.035)], 5), 0.016, 10)

static func _jar(b: T.Build, s: int, f: Transform3D, r: float, h: float) -> void:
	var prof: Array = []
	for p: Vector2 in [Vector2(0.0, 0.0), Vector2(0.52, 0.0), Vector2(0.55, 0.012), Vector2(0.56, 0.03), Vector2(0.7, 0.11), Vector2(0.86, 0.23), Vector2(0.97, 0.37), Vector2(1.0, 0.47), Vector2(0.98, 0.56), Vector2(0.9, 0.67), Vector2(0.75, 0.78), Vector2(0.56, 0.86), Vector2(0.49, 0.9), Vector2(0.5, 0.935), Vector2(0.58, 0.965), Vector2(0.6, 0.985), Vector2(0.56, 1.0), Vector2(0.48, 0.99), Vector2(0.42, 0.93), Vector2(0.42, 0.88), Vector2(0.0, 0.84)]:
		prof.append(Vector2(p.x * r, p.y * h))
	V._turned(b, s, prof, 32, f)

static func _sacks(b: T.Build) -> void:
	const SACK := 0; const TIE := 1; const RED := 2; const GOLD := 3
	for s in 4: b.clear(s)
	_open(b, SACK, RED, Vector3(0.28, 0, 0.05), 0.262, 0.43, 0.545, 1.0)
	_open(b, SACK, GOLD, Vector3(0, 0, -0.42), 0.28, 0.39, 0.505, 2.0)
	_tied(b, SACK, TIE, _at(-0.3, 0, 0), 0.25, 3.0)
	_tied(b, SACK, TIE, Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(-0.05, 0.13, 0.02)), 0.235, 4.0)

static func _spice(b: T.Build) -> void:
	const SACK := 0
	for s in [SACK, 1, 3, 4, 5, 6]: b.clear(s)
	var i := 0
	for k: Array in [[1, -1.0, 0.0, 0.37], [3, -0.5, 0.12, 0.407], [4, 0.0, 0.0, 0.444], [5, 0.5, 0.12, 0.37], [6, 1.0, 0.0, 0.407]]:
		_open(b, SACK, k[0], Vector3(k[1], 0.02, k[2]), 0.23, k[3] + 0.005, k[3] + 0.14, i * 1.7); i += 1

## a full sack with its mouth rolled down round a heap of grain
static func _open(b: T.Build, s: int, grain: int, at: Vector3, r: float, h: float, top: float, seed_: float) -> void:
	const PROF := [Vector2(0.0, 0.0), Vector2(0.72, 0.0), Vector2(0.9, 0.04), Vector2(0.98, 0.14), Vector2(1.0, 0.32), Vector2(0.97, 0.55), Vector2(0.92, 0.74), Vector2(0.9, 0.83), Vector2(0.97, 0.84), Vector2(1.02, 0.89), Vector2(1.02, 0.95), Vector2(0.97, 1.0), Vector2(0.89, 1.0), Vector2(0.84, 0.94), Vector2(0.82, 0.86)]
	_skin(b, s, 28, PROF.size() - 1, func(u: float, v: float) -> Vector3:
		var q := v * (PROF.size() - 1); var i := mini(int(q), PROF.size() - 2); var p := (PROF[i] as Vector2).lerp(PROF[i + 1], q - i)
		var a := u * TAU; var up := smoothstep(0.1, 0.6, p.y)
		var w := 1.0 + 0.025 * sin(a * 3.0 + seed_) + 0.018 * sin(a * 11.0 + seed_ * 2.0) * up * (1.0 if v < 0.55 else 0.5)
		return at + Vector3(sin(a) * p.x * r * w, p.y * h + 0.008 * sin(a * 2.0 + seed_) * up, cos(a) * p.x * r * w))
	_skin(b, grain, 24, 6, func(u: float, v: float) -> Vector3:
		var a := u * TAU; var rr := (1.0 - v) * r * 0.86
		return at + Vector3(sin(a) * rr, h * 0.9 + (top - at.y - h * 0.9) * (1.0 - pow(1.0 - v, 1.7)) + 0.006 * sin(a * 5.0 + seed_ + v * 9.0) * (1.0 - v), cos(a) * rr))

## a full sack tied at the neck
static func _tied(b: T.Build, s: int, tie: int, f: Transform3D, r: float, seed_: float) -> void:
	const PROF := [Vector2(0.0, 0.0), Vector2(0.7, 0.0), Vector2(0.9, 0.05), Vector2(1.0, 0.18), Vector2(1.0, 0.34), Vector2(0.93, 0.48), Vector2(0.74, 0.57), Vector2(0.45, 0.6), Vector2(0.27, 0.592 + 0.03), Vector2(0.24, 0.645), Vector2(0.3, 0.67), Vector2(0.42, 0.7), Vector2(0.45, 0.72), Vector2(0.36, 0.71), Vector2(0.16, 0.66)]
	_skin(b, s, 28, PROF.size() - 1, func(u: float, v: float) -> Vector3:
		var q := v * (PROF.size() - 1); var i := mini(int(q), PROF.size() - 2); var p := (PROF[i] as Vector2).lerp(PROF[i + 1], q - i)
		var a := u * TAU; var pinch := smoothstep(0.35, 0.6, p.y)
		var w := 1.0 + 0.03 * sin(a * 3.0 + seed_) * (1.0 - pinch) + 0.09 * sin(a * 9.0 + seed_) * pinch
		return f * Vector3(sin(a) * p.x * r * w, p.y * 0.95 + (0.012 * sin(a * 9.0 + seed_) if p.y > 0.68 else 0.0), cos(a) * p.x * r * w))
	var ring: Array = []
	for k in 41: ring.append(f * Vector3(cos(k * TAU / 20.0) * r * 0.28, 0.602 + k * 0.0004, sin(k * TAU / 20.0) * r * 0.28))
	ring.append(f * Vector3(r * 0.42, 0.57, 0.02)); ring.append(f * Vector3(r * 0.55, 0.52, 0.05))
	V._tube(b, tie, ring, 0.009, 6)

## a sheet of points at(u, v), smooth all over; closed shapes just meet themselves. `flip` turns its face the other way
static func _skin(b: T.Build, s: int, nu: int, nv: int, at: Callable, flip := false) -> void:
	var g: Array[PackedVector3Array] = []
	for j in nv + 1:
		var row := PackedVector3Array()
		for i in nu + 1: row.append(at.call(float(i) / nu, float(j) / nv))
		g.append(row)
	var wrap := g[nv / 2][0].distance_to(g[nv / 2][nu]) < 0.0005
	var base := b.v[s].size()
	for j in nv + 1:
		for i in nu + 1:
			var i0 := i - 1; var i1 := i + 1
			if i0 < 0: i0 = nu - 1 if wrap else 0
			if i1 > nu: i1 = 1 if wrap else nu
			var jm := clampi(j, 1, nv - 1)                                                       # at a pole, look from the next ring
			var du := g[j][i1] - g[j][i0]
			if du.length_squared() < 1e-9: du = g[jm][i1] - g[jm][i0]
			var n := du.cross(g[mini(j + 1, nv)][i] - g[maxi(j - 1, 0)][i])
			n = n.normalized() if n.length_squared() > 1e-14 else Vector3.UP
			b.vert(s, g[j][i], -n if flip else n)
	for j in nv:
		for i in nu:
			var c := base + j * (nu + 1) + i; var e := c + nu + 1
			if g[j][i].distance_squared_to(g[j][i + 1]) > 1e-10: b.tri(s, c, c + 1, e + 1)
			if g[j + 1][i].distance_squared_to(g[j + 1][i + 1]) > 1e-10: b.tri(s, c, e + 1, e)
