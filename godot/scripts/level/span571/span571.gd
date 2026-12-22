extends RefCounted
## span571: the railings, posts and lamps of the bridges and the cableway hold up close (PC tier only; `--no-span571` = as
## before). They were six- and eight-sided sticks: a freight railing of two loose pipes, a lacquer post with a paper-hat tip,
## a parapet whose rings are octagons, signal lamps with octagon lenses. Now round pipes with couplings and clips, a turned
## finial, round studs and rings, ribbed lenses under proper hoods, twisted queue ropes.
## Same outer sizes, places, materials and lamp marks; the railings' colliders are separate and untouched. The kit loader
## (routes_look.gd) calls dress() once per model, so every copy shares one mesh; there are many copies, so shapes stay lean.
const T := preload("res://scripts/level/tall532/tall532.gd")
const V := preload("res://scripts/level/volt558/volt558.gd")
const Device := preload("res://scripts/device.gd")
const ALONG := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))      # a lathe's y runs along +x
const FRONT := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))      # a lathe's y runs out along +z

static var ON := not OS.get_cmdline_user_args().has("--no-span571")

static func dress(path: String, mesh: Mesh) -> Mesh:
	if not ON or mesh == null or Device.tier() != "pc" or Device.lite(): return mesh
	var make: Callable
	match path.get_file().get_basename():
		"rt_rail_freight": make = _freight_rail
		"rt_freight_post": make = _freight_post
		"rt_rail_lacquer": make = _lacquer_rail
		"rt_lacquer_post": make = _lacquer_post
		"rt_parapet": make = _parapet
		"rt_signal_lamp": make = _signal
		"rt_queue_rail": make = _queue
		"rt_pylon_head": make = _pylon_head
		"rt_pylon_arm": make = _pylon_arm
		_: return mesh
	var b := T.Build.new(mesh)
	make.call(b)
	return b.done()

static func _at(x: float, y: float, z: float, turn := Basis.IDENTITY) -> Transform3D: return Transform3D(turn, Vector3(x, y, z))

static func _freight_rail(b: T.Build) -> void:
	const PAINT := 0; const PLATE := 1; const WIRE := 2
	b.clear(PAINT)
	for p: Array in [[1.02, 0.043], [0.55, 0.035]]:
		var y: float = p[0]; var r: float = p[1]
		b.lathe(PAINT, [Vector2(0.0, -1.0), Vector2(r, -1.0), Vector2(r, 1.0), Vector2(0.0, 1.0)], 18, _at(0, y, 0, ALONG))
		for x: float in [-0.5, 0.5]:                                                              # couplings, with a clip to the mesh
			b.lathe(PAINT, [Vector2(r, x - 0.045), Vector2(r + 0.007, x - 0.038), Vector2(r + 0.007, x + 0.038), Vector2(r, x + 0.045)], 18, _at(0, y, 0, ALONG))
	for x: float in [-0.95, 0.95]: b.box(WIRE, Vector3(x, 0.565, 0), Vector3(0.026, 0.79, 0.022))
	for y: float in [0.955, 0.175]: b.box(WIRE, Vector3(0, y, 0), Vector3(1.92, 0.024, 0.022))
	for x: float in [-0.72, 0.0, 0.72]:
		b.box(WIRE, Vector3(x, 0.965, 0), Vector3(0.045, 0.05, 0.05))
		for s: float in [-1.0, 1.0]: b.bolt(WIRE, Vector3(x, 0.085, s * 0.015), Vector3(0, 0, s), 0.016)

static func _freight_post(b: T.Build) -> void:
	const BASE := 0; const PAINT := 1; const STEEL := 2
	b.clear(PAINT); b.clear(STEEL)
	b.lathe(PAINT, [Vector2(0.06, 0.02), Vector2(0.06, 1.11), Vector2(0.066, 1.115), Vector2(0.066, 1.13)], 24)
	V._turned(b, PAINT, [Vector2(0.066, 1.13), Vector2(0.063, 1.15), Vector2(0.05, 1.17), Vector2(0.028, 1.182), Vector2(0.0, 1.185)], 24)
	for y: float in [0.55, 1.02]:
		b.lathe(PAINT, [Vector2(0.06, y - 0.06), Vector2(0.07, y - 0.052), Vector2(0.07, y + 0.052), Vector2(0.06, y + 0.06)], 24)
		b.bolt(STEEL, Vector3(0, y, 0.069), Vector3.BACK, 0.016); b.bolt(STEEL, Vector3(0, y, -0.069), Vector3.FORWARD, 0.016)
	b.lathe(BASE, [Vector2(0.085, 0.04), Vector2(0.085, 0.055), Vector2(0.06, 0.08)], 24)
	for i in 4:
		var d := Basis(Vector3.UP, PI / 4 + i * PI / 2) * Vector3.BACK
		b.box(BASE, Vector3(0, 0.08, 0) + d * 0.085, Vector3(0.012, 0.08, 0.06), Basis(Vector3.UP, PI / 4 + i * PI / 2))
		b.lathe(STEEL, [Vector2(0.024, 0.04), Vector2(0.024, 0.045), Vector2(0.0, 0.045)], 12, _at(d.x * 0.15, 0, d.z * 0.15))
		b.bolt(STEEL, Vector3(0, 0.045, 0) + d * 0.15, Vector3.UP, 0.016)

static func _lacquer_rail(b: T.Build) -> void:
	const RED := 0; const BRASS := 1
	b.keep(BRASS, func(p: Vector3) -> bool: return p.y > 0.9)
	for i in 5:
		var x := -0.8 + i * 0.4
		for s: float in [-1.0, 1.0]:
			var f := _at(x, 0.4, 0, Basis(Vector3(s, 0, 0), Vector3(0, 0, s), Vector3(0, -1, 0)))
			b.lathe(BRASS, [Vector2(0.06, 0.0), Vector2(0.06, 0.018), Vector2(0.05, 0.027), Vector2(0.042, 0.02)], 16, f)
			V._turned(b, BRASS, [Vector2(0.042, 0.02), Vector2(0.03, 0.033), Vector2(0.014, 0.039), Vector2(0.0, 0.04)], 12, f)
		for y: float in [0.665, 0.935]:                                                           # collars where the short posts meet the rails
			b.box(BRASS, Vector3(x, y, 0), Vector3(0.064, 0.03, 0.064))
	for x: float in [-0.6, -0.2, 0.2, 0.6]:
		for s: float in [-1.0, 1.0]:
			b.lathe(BRASS, [Vector2(0.018, 0.08), Vector2(0.014, 0.088), Vector2(0.0, 0.09)], 12, _at(x, 1.0, 0, Basis(Vector3(s, 0, 0), Vector3(0, 0, s), Vector3(0, -1, 0))))

static func _lacquer_post(b: T.Build) -> void:
	const RED := 1; const BRASS := 2
	b.keep(RED, func(p: Vector3) -> bool: return p.y < 1.38)
	b.keep(BRASS, func(p: Vector3) -> bool: return p.y < 1.5)
	b.lathe(RED, [Vector2(0.1, 1.41), Vector2(0.1, 1.425), Vector2(0.075, 1.435)], 28)
	V._turned(b, RED, [Vector2(0.066, 1.435), Vector2(0.06, 1.445), Vector2(0.075, 1.465), Vector2(0.09, 1.49), Vector2(0.092, 1.51), Vector2(0.08, 1.535), Vector2(0.055, 1.56), Vector2(0.036, 1.58)], 28)
	V._turned(b, BRASS, [Vector2(0.036, 1.575), Vector2(0.044, 1.58), Vector2(0.044, 1.59), Vector2(0.03, 1.6), Vector2(0.03, 1.612), Vector2(0.018, 1.628), Vector2(0.0, 1.645)], 20)
	for y: float in [0.3, 1.24]:                                                                  # brass sleeves, with studs
		for i in 4:
			var t := Basis(Vector3.UP, i * PI / 2)
			b.box(BRASS, t * Vector3(0, y, 0.112), Vector3(0.232, 0.07, 0.008), t)
			for x: float in [-0.07, 0.07]: b.lathe(BRASS, [Vector2(0.013, 0.114), Vector2(0.01, 0.123), Vector2(0.0, 0.125)], 10, Transform3D(t * FRONT, t * Vector3(x, y, 0)))

static func _parapet(b: T.Build) -> void:
	const PANEL := 2; const IRON := 3
	b.clear(IRON)
	b.lathe(IRON, [Vector2(0.0, -1.0), Vector2(0.02, -1.0), Vector2(0.02, 1.0), Vector2(0.0, 1.0)], 14, _at(0, 1.02, 0, ALONG))
	for i in 8:
		var x := -0.875 + i * 0.25
		V._turned(b, IRON, [Vector2(0.03, 0.74), Vector2(0.028, 0.752), Vector2(0.013, 0.765), Vector2(0.011, 0.84), Vector2(0.018, 0.855), Vector2(0.018, 0.865), Vector2(0.011, 0.88), Vector2(0.011, 1.01)], 10, _at(x, 0, 0))
		var ring: Array = []
		for k in 19: ring.append(Vector3(x + 0.125 + cos(k * TAU / 18.0) * 0.06, 0.9 + sin(k * TAU / 18.0) * 0.06, 0))
		V._tube(b, IRON, ring, 0.0115, 6)
		b.box(IRON, Vector3(x + 0.125, 0.985, 0), Vector3(0.012, 0.05, 0.012))                    # a short stem to the rail above
		for s: float in [-1.0, 1.0]: b.box(IRON, Vector3(x + 0.125 + s * 0.093, 0.9, 0), Vector3(0.05, 0.01, 0.01))

static func _signal(b: T.Build) -> void:
	const IRON := 0; const CASE := 1; const BRASS := 4
	for s in [IRON, 2, 3]: b.clear(s)
	b.lathe(IRON, [Vector2(0.11, 0.0), Vector2(0.11, 0.02), Vector2(0.075, 0.03), Vector2(0.07, 0.09), Vector2(0.052, 0.1), Vector2(0.052, 1.47), Vector2(0.075, 1.475), Vector2(0.075, 1.5)], 24)
	for i in 4: b.bolt(IRON, Vector3(sin(i * TAU / 4.0 + 0.785) * 0.092, 0.02, cos(i * TAU / 4.0 + 0.785) * 0.092), Vector3.UP, 0.012)
	for y: float in [1.35 - 0.05, 1.35 + 0.05]: b.lathe(IRON, [Vector2(0.052, y - 0.012), Vector2(0.06, y - 0.012), Vector2(0.06, y + 0.012), Vector2(0.052, y + 0.012)], 24)
	for x: float in [-0.095, 0.095]: b.bolt(IRON, Vector3(x, 1.35, 0.075), Vector3.BACK, 0.01)
	b.box(CASE, Vector3(0, 2.305, 0), Vector3(0.39, 0.016, 0.25))                                  # a lid that sheds rain
	for y: float in [1.72, 2.08]: b.box(IRON, Vector3(0.186, y, 0.04), Vector3(0.016, 0.07, 0.05))
	b.box(IRON, Vector3(-0.186, 1.9, 0.04), Vector3(0.016, 0.06, 0.03))
	for lens: Array in [[2, 2.1], [3, 1.7]]:
		var f := _at(0, lens[1], 0, FRONT)
		b.lathe(IRON, [Vector2(0.134, 0.11), Vector2(0.134, 0.135), Vector2(0.112, 0.135), Vector2(0.108, 0.115)], 28, f)
		var prof: Array = []                                                                     # the ribs of a signal lens
		for i in 9:
			var r := 0.11 * (1.0 - i / 9.0); prof.append(Vector2(r, 0.118 + 0.034 * (1.0 - (r / 0.11) * (r / 0.11)) + (0.004 if i % 2 == 1 else 0.0)))
		prof.append(Vector2(0.0, 0.154))
		V._turned(b, lens[0], prof, 28, f)
		const N := 20                                                                            # the hood: longer at the top, open underneath
		for i in N:
			var q: Array = []
			for a: float in [lerpf(-2.0, 2.0, float(i) / N), lerpf(-2.0, 2.0, float(i + 1) / N)]:
				var o := Vector3(sin(a), cos(a), 0); var z := 0.23 - 0.07 * smoothstep(0.6, 2.0, absf(a))
				q.append([o, Vector3(0, lens[1], 0), z])
			for w: Array in [[0.133, 1.0], [0.126, -1.0]]:
				var c := b.v[IRON].size()
				for e: Array in q:
					b.vert(IRON, e[1] + e[0] * w[0] + Vector3(0, 0, 0.115), e[0] * w[1]); b.vert(IRON, e[1] + e[0] * w[0] + Vector3(0, 0, e[2]), e[0] * w[1])
				b.tri(IRON, c, c + 1, c + 3); b.tri(IRON, c, c + 3, c + 2)
			b.quad(IRON, q[0][1] + q[0][0] * 0.126 + Vector3(0, 0, q[0][2]), q[0][1] + q[0][0] * 0.133 + Vector3(0, 0, q[0][2]), q[1][1] + q[1][0] * 0.133 + Vector3(0, 0, q[1][2]), q[1][1] + q[1][0] * 0.126 + Vector3(0, 0, q[1][2]), Vector3.BACK)

static func _queue(b: T.Build) -> void:
	const BRASS := 0; const ROPE := 1
	b.clear(BRASS); b.clear(ROPE)
	for x: float in [-1.0, 1.0]:
		var f := _at(x, 0, 0)
		V._turned(b, BRASS, [Vector2(0.16, 0.0), Vector2(0.16, 0.014), Vector2(0.15, 0.024), Vector2(0.1, 0.034), Vector2(0.05, 0.045), Vector2(0.03, 0.07), Vector2(0.027, 0.1), Vector2(0.0265, 0.5), Vector2(0.0265, 0.84)], 28, f)
		b.lathe(BRASS, [Vector2(0.027, 0.835), Vector2(0.04, 0.84), Vector2(0.04, 0.885), Vector2(0.027, 0.89), Vector2(0.024, 0.91)], 24, f)
		V._ball(b, BRASS, Vector3(x, 0.95, 0), 0.05)
		var s := -signf(x)                                                                       # the hook ring and the rope's brass end
		b.lathe(BRASS, [Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.033, 0.01), Vector2(0.03, 0.07), Vector2(0.024, 0.075)], 16, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(s, -0.5, 0).normalized())), Vector3(x + s * 0.042, 0.872, 0)))
	var pts: Array = []
	for i in 41:
		var t := i / 40.0; var u := t * 2.0 - 1.0
		pts.append(Vector3(u * 0.93, 0.664 + 0.174 * u * u, 0))
	V._rope(b, ROPE, pts, 0.026)

static func _pylon_head(b: T.Build) -> void:
	const PAINT := 0; const IRON := 1; const BRASS := 2; const GLASS := 3; const GLOW := 4
	b.keep(PAINT, func(p: Vector3) -> bool: return p.y < 0.3)
	b.clear(IRON); b.clear(BRASS); b.clear(GLASS); b.clear(GLOW)
	b.lathe(PAINT, [Vector2(0.215, 0.715), Vector2(0.222, 0.72), Vector2(0.222, 0.735), Vector2(0.21, 0.742)], 32)
	V._turned(b, PAINT, [Vector2(0.21, 0.742), Vector2(0.185, 0.768), Vector2(0.14, 0.8), Vector2(0.09, 0.828), Vector2(0.05, 0.85), Vector2(0.03, 0.872)], 32)
	b.lathe(PAINT, [Vector2(0.0, 0.715), Vector2(0.215, 0.715)], 32)
	for i in 4:
		var d := Vector3(1 if i % 2 == 0 else -1, 0, 1 if i < 2 else -1)
		V._tube(b, IRON, [d * 0.235 + Vector3(0, 0.1, 0), d * 0.105 + Vector3(0, 0.95, 0)], 0.015, 10)
		b.lathe(IRON, [Vector2(0.036, 0.12), Vector2(0.036, 0.135), Vector2(0.018, 0.145)], 14, _at(d.x * 0.231, 0, d.z * 0.231))
	for y: float in [0.36, 0.62]: b.hoop(IRON, Vector3(0, y, 0), 0.168, 0.006, 28)
	b.lathe(BRASS, [Vector2(0.2, 0.12), Vector2(0.2, 0.135), Vector2(0.18, 0.15), Vector2(0.18, 0.225), Vector2(0.165, 0.235), Vector2(0.0, 0.235)], 32)
	b.lathe(BRASS, [Vector2(0.03, 0.865), Vector2(0.036, 0.875), Vector2(0.036, 0.9), Vector2(0.0185, 0.915), Vector2(0.0185, 1.73)], 18)
	V._ball(b, BRASS, Vector3(0, 1.78, 0), 0.06)
	b.lathe(GLASS, [Vector2(0.16, 0.235), Vector2(0.16, 0.715)], 28)
	V._ball(b, GLOW, Vector3(0, 0.48, 0), 0.1)
	b.lathe(BRASS, [Vector2(0.04, 0.235), Vector2(0.04, 0.38)], 16)

static func _pylon_arm(b: T.Build) -> void:
	const IRON := 0; const WHEEL := 2
	b.clear(WHEEL)
	var f := _at(1.0, -0.22, 0, FRONT)                                                           # a grooved pulley between two cheeks
	b.lathe(WHEEL, [Vector2(0.03, -0.03), Vector2(0.03, -0.018), Vector2(0.105, -0.018), Vector2(0.11, -0.03), Vector2(0.14, -0.03), Vector2(0.14, -0.022), Vector2(0.118, 0.0), Vector2(0.14, 0.022), Vector2(0.14, 0.03), Vector2(0.11, 0.03), Vector2(0.105, 0.018), Vector2(0.03, 0.018), Vector2(0.03, 0.03), Vector2(0.0, 0.03)], 32, f)
	for s: float in [-1.0, 1.0]:
		b.box(IRON, Vector3(1.0, -0.16, s * 0.045), Vector3(0.045, 0.2, 0.012))
		b.bolt(IRON, Vector3(1.0, -0.22, s * 0.05), Vector3(0, 0, s), 0.024)
		for x: float in [0.12, 0.34, 0.56, 0.78]: b.bolt(IRON, Vector3(x, 0.0, s * 0.154), Vector3(0, 0, s), 0.014)
