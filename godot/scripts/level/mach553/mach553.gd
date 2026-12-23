extends RefCounted
## mach553: the kit's small machines up close (PC tier only; `--no-mach553` = as before).
##  - vent stack: its fan sat inside a solid lid and the blades' corners poked out of the top; the lid is an open well with
##    the fan turning in it under a wire guard. A foot flange, a lap seam and a hatch on the plain drum.
##  - generator: a plain yellow block; louvres, a service door with hinges and a latch, a fuel cap, collars and bolts.
##  - antenna: bare sticks on a block; a junction box with its cable up the mast, clamps, and bolts on the foot.
## Same materials, colours, outer size, spin, lamps and colliders. Each mesh is baked once, on the first one placed.
const T := preload("res://scripts/level/tall532/tall532.gd")
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-mach553")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## called by Kit.place with the model it just made
static func dress(prop: String, model: Node) -> void:
	if not prop in ["vent_stack", "generator", "antenna"] or not on(): return
	var mi := model.find_child(prop + "_body", true, false) as MeshInstance3D
	if mi == null or mi.mesh == null: return
	if not _made.has(prop):
		var b := T.Build.new(mi.mesh)
		match prop:
			"vent_stack": _vent(b)
			"generator": _gen(b)
			"antenna": _mast(b)
		_made[prop] = b.done()
	mi.mesh = _made[prop]

static func _vent(b: T.Build) -> void:
	var dark := 0; var drum := 1; var brass := 2
	b.keep(dark, func(p: Vector3) -> bool: return p.y < 1.0)       # the lid goes, the foot stays
	b.lathe(dark, [Vector2(0.41, 2.62), Vector2(0.5, 2.68), Vector2(0.52, 2.72), Vector2(0.52, 3.0), Vector2(0.5, 3.03),
		Vector2(0.46, 3.03), Vector2(0.45, 3.0), Vector2(0.45, 2.715), Vector2(0.0, 2.715)], 40)
	# the wire guard over the fan
	for r: float in [0.15, 0.3]: b.hoop(dark, Vector3(0, 3.06, 0), r, 0.009, 28)
	for k in 4: b.box(dark, Vector3(0, 3.045, 0), Vector3(0.95, 0.016, 0.016), Basis(Vector3.UP, k * PI / 4.0))
	for k in 8:
		var n := Vector3(sin((k + 0.5) * TAU / 8.0), 0, cos((k + 0.5) * TAU / 8.0))
		b.bolt(dark, n * 0.519 + Vector3(0, 2.86, 0), n, 0.02)
	b.lathe(drum, preload("res://scripts/level/g932/g932.gd").up([Vector2(0.415, 0.36), Vector2(0.47, 0.345), Vector2(0.52, 0.345), Vector2(0.52, 0.3)]), 40)   # g932
	for k in 12:
		var n := Vector3(sin((k + 0.5) * TAU / 12.0), 0, cos((k + 0.5) * TAU / 12.0))
		b.bolt(dark, n * 0.495 + Vector3(0, 0.345, 0), Vector3.UP, 0.018)
	for a: float in [PI * 0.5, PI * 1.25]:                          # lap seams up the drum
		var n := Vector3(sin(a), 0, cos(a))
		for y: float in [0.51, 1.305, 2.29]:
			var h := 0.28 if y < 0.6 else (1.1 if y < 2.0 else 0.66)
			b.box(drum, n * 0.408 + Vector3(0, y, 0), Vector3(0.09, h, 0.025), Basis(Vector3.UP, a))
			for i in int(h / 0.13): b.bolt(drum, n * 0.42 + Vector3(0, y - h * 0.5 + 0.07 + i * 0.13, 0), n, 0.013)
	var back := Basis(Vector3.UP, PI)                               # the hatch round the back
	b.box(drum, Vector3(0, 1.3, -0.415), Vector3(0.36, 0.46, 0.05), back)
	b.box(brass, Vector3(0.13, 1.3, -0.45), Vector3(0.03, 0.12, 0.03), back)
	for x: float in [-0.15, 0.15]:
		for y: float in [1.11, 1.49]: b.bolt(dark, Vector3(x, y, -0.44), Vector3.FORWARD, 0.016)

static func _louvre(b: T.Build, dark: int, frame: int, at: Vector3, w: float, h: float, out: float) -> void:
	b.box(dark, at + Vector3(0, 0, 0.004 * out), Vector3(w, h, 0.012))
	for y: float in [-0.5, 0.5]: b.box(frame, at + Vector3(0, y * h, 0.012 * out), Vector3(w + 0.03, 0.025, 0.03))
	for x: float in [-0.5, 0.5]: b.box(frame, at + Vector3(x * w, 0, 0.012 * out), Vector3(0.025, h, 0.03))
	var n := int(h / 0.075)
	for i in n: b.box(frame, at + Vector3(0, (float(i) + 0.5) / n * h - h * 0.5, 0.016 * out), Vector3(w - 0.02, 0.05, 0.008), Basis(Vector3.RIGHT, 0.6 * out))

static func _gen(b: T.Build) -> void:
	var dark := 0; var yellow := 2; var brass := 7; var steel := 10
	_louvre(b, dark, yellow, Vector3(-0.44, 0.86, 0.6), 0.48, 0.42, 1.0)
	_louvre(b, dark, yellow, Vector3(0.4, 0.86, -0.6), 0.5, 0.42, -1.0)
	b.box(yellow, Vector3(-0.33, 0.84, -0.605), Vector3(0.72, 0.68, 0.025))       # the service door
	for y: float in [0.62, 1.06]: b.box(dark, Vector3(-0.69, y, -0.615), Vector3(0.05, 0.1, 0.03))
	b.box(steel, Vector3(-0.03, 0.84, -0.63), Vector3(0.03, 0.14, 0.03))
	for x: float in [-0.62, -0.04]:
		for y: float in [0.55, 1.13]: b.bolt(dark, Vector3(x, y, -0.617), Vector3.FORWARD, 0.015)
	for x: float in [-0.88, 0.88]:
		for z: float in [-0.58, 0.58]: b.bolt(dark, Vector3(x, 0.2, z), Vector3.UP, 0.028)
	b.box(yellow, Vector3(0.0, 1.302, 0), Vector3(1.2, 0.02, 0.86))               # the lid plate on top
	for x: float in [-0.55, 0.0, 0.55]:
		for z: float in [-0.39, 0.39]: b.bolt(dark, Vector3(x, 1.312, z), Vector3.UP, 0.016)
	b.lathe(dark, [Vector2(0.13, 1.31), Vector2(0.13, 1.335), Vector2(0.095, 1.35), Vector2(0.095, 1.39), Vector2(0.07, 1.39)], 20, Transform3D(Basis.IDENTITY, Vector3(0.55, 0, -0.3)))
	b.lathe(brass, [Vector2(0.08, 1.31), Vector2(0.08, 1.35), Vector2(0.1, 1.352), Vector2(0.1, 1.385), Vector2(0.085, 1.395), Vector2(0.0, 1.395)], 20, Transform3D(Basis.IDENTITY, Vector3(-0.42, 0, 0.24)))
	for k in 4: b.bolt(dark, Vector3(0.21 + 0.38 * (k % 2) - 0.29, 0.72 + 0.36 * (k / 2), 0.63), Vector3.BACK, 0.013)
	b.lathe(steel, [Vector2(0.12, 0.0), Vector2(0.12, 0.012), Vector2(0.05, 0.03), Vector2(0.0, 0.03)], 20, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.985, 0.6, 0.2)))
	for k in 5: b.bolt(dark, Vector3(0.995, 0.6 + 0.085 * cos(k * TAU / 5.0), 0.2 + 0.085 * sin(k * TAU / 5.0)), Vector3.RIGHT, 0.014)

static func _mast(b: T.Build) -> void:
	var dark := 0; var steel := 1; var brass := 2
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.23, 0.23]: b.bolt(dark, Vector3(x, 0.2, z), Vector3.UP, 0.024)
	# the legs lean in to the mast: a shoe under each and a clamp where the rings hold them
	for foot: Vector3 in [Vector3(0.255, 0.2, 0.0), Vector3(-0.13, 0.2, 0.21), Vector3(-0.13, 0.2, -0.21)]:
		b.lathe(dark, [Vector2(0.05, 0.0), Vector2(0.05, 0.05), Vector2(0.03, 0.07)], 14, Transform3D(Basis.IDENTITY, foot))
		var head := Vector3(foot.x * 0.22, 4.4, foot.z * 0.22)
		for y: float in [1.0, 1.9, 2.8, 3.6]:
			b.box(brass, foot.lerp(head, (y - 0.2) / 4.2), Vector3(0.05, 0.06, 0.05))
	b.box(dark, Vector3(0.0, 0.36, 0.03), Vector3(0.2, 0.3, 0.12))                # the junction box
	b.box(steel, Vector3(0.0, 0.36, 0.095), Vector3(0.16, 0.26, 0.012))
	b.bolt(brass, Vector3(0.055, 0.36, 0.1), Vector3.BACK, 0.014)
	b.lathe(dark, [Vector2(0.013, 0.5), Vector2(0.013, 4.4)], 10)                 # and its cable
	b.lathe(steel, [Vector2(0.075, 4.36), Vector2(0.075, 4.42), Vector2(0.03, 4.45), Vector2(0.02, 4.45)], 20)
