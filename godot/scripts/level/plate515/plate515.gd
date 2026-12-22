extends RefCounted
## plate515 (PC only, `--no-plate515` leaves it out): what the Crane Bot brings out in its second phase, up close.
## The blast shutter over its cab was one flat slab with eight balls stuck on; the rivet buzzers were a plain drum with a
## ball on it and a flat stick for a rotor. The shutter is now three lapped armour slats in a bolted frame with side
## clamps and a hooded slit; a buzzer has a pressed shell with a seam and vents, a curved eye, a rivet barrel, two skids
## and twisted blades. Same size, places, colours, glow, motion and hit areas; fewer pieces to draw than before.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-plate515") and preload("res://scripts/device.gd").tier() == "pc"
const Look := preload("res://scripts/level/hazards/look.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const T550 := preload("res://scripts/level/truss550/truss550.gd")

static func _keep(key: String, make: Callable) -> Mesh: return T550._keep("515" + key, make)

## with the arena, so nothing is built during the fight
static func warm() -> void:
	if not ON: return
	for k: Array in [["slats", _slats], ["frame", _frame], ["slit", _slit], ["shell", _shell], ["works", _works], ["eye", _eye], ["blades", _blades]]: _keep(k[0], k[1])

# ---------------------------------------------------------------- the shutter: 2.3 x 1.5, its front 0.1 out
static func shutter(n: Node3D) -> void:
	Look.piece(n, _keep("slats", _slats), Look.mat("metal:#5b6068"))
	for y: float in [-0.55, 0.55]: Look.piece(n, D505.box(Vector3(2.34, 0.16, 0.2)), Look.mat("hazard"), Vector3(0, y, 0))
	Look.piece(n, _keep("frame", _frame), Look.mat("metal:#2a2e34"))
	Look.piece(n, _keep("slit", _slit), Look.mat("glow:#ff3a2a:6"), Vector3(0, 0.25, 0.09), false)

static func _slats(st: SurfaceTool) -> void:
	J535._box(st, Vector3(2.2, 1.46, 0.1), Vector3(0, 0, -0.03), 0.01)
	for y: float in [-0.29, 0.0]:                     # lapped like roof tiles, the foot of each standing proud
		var one := J535._tool(); D505._add_box(one, Vector3(2.16, 0.33, 0.06), Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3.ZERO), 0.012); one.index()
		J535._put(st, one.commit(), Vector3(0, y - 0.01, 0.05))
	for y: float in [0.33, 0.7]: J535._box(st, Vector3(2.16, 0.07 if y < 0.5 else 0.08, 0.07), Vector3(0, y + (0.06 if y < 0.5 else 0.0), 0.04), 0.012)
	J535._box(st, Vector3(2.16, 0.08, 0.07), Vector3(0, -0.7, 0.04), 0.012)
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.42, 0.2, 0.06), Vector3(0.87 * s, 0.25, 0.05), 0.012)      # solid either side of the slit

static func _frame(st: SurfaceTool) -> void:
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.09, 1.5, 0.2), Vector3(1.11 * s, 0, 0.0), 0.018)
		for y: float in [-0.28, 0.28]:                # clamps that grip the cab's corners
			J535._box(st, Vector3(0.14, 0.22, 0.26), Vector3(1.1 * s, y, -0.02), 0.025)
			st.append_from(K511.tube(0.045, 0.045, 0.28), 0, Transform3D(Basis.IDENTITY, Vector3(1.1 * s, y, 0.11)))
	J535._box(st, Vector3(1.36, 0.035, 0.09), Vector3(0, 0.312, 0.085), 0.008); J535._box(st, Vector3(1.36, 0.03, 0.06), Vector3(0, 0.19, 0.075), 0.008)
	J535._box(st, Vector3(1.3, 0.1, 0.02), Vector3(0, 0.25, 0.055), 0.004)
	for x: float in [-0.93, -0.31, 0.31, 0.93]:
		for y: float in [-0.35, -0.05]: _bolt(st, Vector3(x, y, 0.088), 0.045, 0.035)
	for x: float in [-0.99, -0.76, 0.76, 0.99]: _bolt(st, Vector3(x, 0.25, 0.079), 0.032, 0.03)

static func _bolt(st: SurfaceTool, at: Vector3, r: float, hi: float, toward := Vector3.BACK) -> void:
	var one := J535._tool(); D505._add_bolt(one, at, r, hi, toward); one.index(); J535._put(st, one.commit())

static func _slit(st: SurfaceTool) -> void: J535._box(st, Vector3(1.2, 0.08, 0.04), Vector3.ZERO, 0.016)

# ---------------------------------------------------------------- a rivet buzzer: a 0.36 drum, faces +z
## returns the eye (it changes colour) and fills the rotor
static func buzzer(n: Node3D, rotor: Node3D) -> MeshInstance3D:
	Look.piece(n, _keep("shell", _shell), Look.mat("paint:#e2b12c"))
	Look.piece(n, _keep("works", _works), Look.mat("metal:#3a3f48"))
	Look.piece(rotor, _keep("blades", _blades), Look.mat("metal:#20242a"), Vector3.ZERO, false)
	return Look.piece(n, _keep("eye", _eye), Look.mat("glow:#ff3a2a:4"), Vector3.ZERO, false)

static func _shell(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0.17, 0.15), Vector2(0.2, 0.15), Vector2(0.3, 0.115), Vector2(0.345, 0.08), Vector2(0.36, 0.05), Vector2(0.345, 0.044), Vector2(0.345, 0.034),
		Vector2(0.356, 0.028), Vector2(0.325, -0.06), Vector2(0.29, -0.1), Vector2(0.2, -0.115), Vector2(0, -0.115)]))
	for s: float in [-1.0, 1.0]:                      # cheeks that hold the skids
		var one := J535._tool(); D505._add_box(one, Vector3(0.1, 0.11, 0.24), Transform3D.IDENTITY, 0.03); one.index()
		st.append_from(one.commit(), 0, Transform3D(Basis(Vector3.BACK, 0.25 * s), Vector3(0.335 * s, -0.01, -0.02)))

static func _works(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.31), Vector2(0.035, 0.31), Vector2(0.04, 0.26), Vector2(0.075, 0.25), Vector2(0.13, 0.225), Vector2(0.17, 0.185), Vector2(0.185, 0.14), Vector2(0, 0.13)]))
	for i in 10:                                      # cooling fins round the motor
		var a := TAU * i / 10; st.append_from(_slab(Vector3(0.018, 0.07, 0.07)), 0, Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * 0.16 + Vector3(0, 0.185, 0)))
	J535._put(st, K511._lathe([Vector2(0, -0.1), Vector2(0.12, -0.1), Vector2(0.11, -0.14), Vector2(0.06, -0.16), Vector2(0.055, -0.22), Vector2(0.036, -0.225), Vector2(0.036, -0.29), Vector2(0.044, -0.295), Vector2(0.044, -0.31), Vector2(0.02, -0.31), Vector2(0.02, -0.26), Vector2(0, -0.26)]))
	for y: float in [-0.05, 0.05]: _arc(st, 0.33, 0.382, y, 0.022, 0.5)      # lids round the eye
	_arc(st, 0.3, 0.366, 0.0, 0.09, 0.5)
	for s: float in [-1.0, 1.0]:
		J535._rod(st, Vector3(0.35 * s, -0.04, 0.08), Vector3(0.33 * s, -0.24, 0.12), 0.014); J535._rod(st, Vector3(0.35 * s, -0.04, -0.12), Vector3(0.33 * s, -0.24, -0.14), 0.014)
		J535._rod(st, Vector3(0.33 * s, -0.24, -0.22), Vector3(0.33 * s, -0.24, 0.18), 0.018); J535._rod(st, Vector3(0.33 * s, -0.24, 0.18), Vector3(0.33 * s, -0.2, 0.24), 0.018)
		for i in 3: _bolt(st, Vector3(0.39 * s, -0.01, -0.09 + i * 0.07), 0.014, 0.012, Vector3.RIGHT * s)
	for i in 4: J535._box(st, Vector3(0.12, 0.012, 0.03), Vector3(0, -0.05 + i * 0.026, -0.335), 0.003)      # vents at the back

static func _slab(sz: Vector3) -> Mesh:
	var st := J535._tool(); D505._add_box(st, sz, Transform3D.IDENTITY, 0.004); st.index(); return st.commit()

static func _eye(st: SurfaceTool) -> void: _arc(st, 0.35, 0.374, 0.0, 0.08, 0.38)

## a band bent round the Y axis, `half` radians to each side of +z
static func _arc(st: SurfaceTool, r0: float, r1: float, y: float, h: float, half: float) -> void:
	const N := 12
	var p := func(r: float, a: float, yy: float) -> Vector3: return Vector3(sin(a) * r, y + yy * h * 0.5, cos(a) * r)
	for i in N:
		var a := lerpf(-half, half, float(i) / N); var b := lerpf(-half, half, float(i + 1) / N); var m := (a + b) * 0.5
		J535._face(st, [p.call(r1, a, -1.0), p.call(r1, b, -1.0), p.call(r1, b, 1.0), p.call(r1, a, 1.0)], Vector3(sin(m), 0, cos(m)))
		for s: float in [-1.0, 1.0]: J535._face(st, [p.call(r0, a, s), p.call(r0, b, s), p.call(r1, b, s), p.call(r1, a, s)], Vector3(0, s, 0))
	for s: float in [-1.0, 1.0]: J535._face(st, [p.call(r0, half * s, -1.0), p.call(r1, half * s, -1.0), p.call(r1, half * s, 1.0), p.call(r0, half * s, 1.0)], Vector3(cos(half) * s, 0, -sin(half)))

static func _blades(st: SurfaceTool) -> void:
	J535._put(st, K511._lathe([Vector2(0, 0.045), Vector2(0.03, 0.04), Vector2(0.05, 0.015), Vector2(0.05, -0.02), Vector2(0, -0.02)]))
	for s: float in [1.0, -1.0]:
		var ring := func(t: float) -> Array:         # four corners of the blade's cut at t (0 hub .. 1 tip): twisted, tapered
			var w := lerpf(0.034, 0.05, minf(t * 3.0, 1.0)) * lerpf(1.0, 0.62, t * t); var tw := lerpf(0.55, 0.18, t); var th := lerpf(0.008, 0.004, t)
			var c := Vector3(lerpf(0.03, 0.475, t) * s, 0.0, 0.0); var e := Vector3(0, sin(tw) * s, cos(tw)) * w; var u := Vector3(0, cos(tw), -sin(tw) * s) * th
			return [c - e, c + u, c + e, c - u]
		for i in 6:
			var a: Array = ring.call(i / 6.0); var b: Array = ring.call((i + 1) / 6.0); var mid: Vector3 = (a[0] + a[2] + b[0] + b[2]) * 0.25
			for k in 4: J535._face(st, [a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]], (a[k] + a[(k + 1) % 4] + b[k] + b[(k + 1) % 4]) * 0.25 - mid)
		var tip: Array = ring.call(1.0); J535._face(st, tip, Vector3(s, 0, 0))
