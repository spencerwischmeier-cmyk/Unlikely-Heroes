extends RefCounted
## bank548 (`--no-bank548` leaves it out; PC only): the Signal Mast's own machines up close. The gallery's screen console was
## three plain boxes with ball buttons, the catwalk's wind baffles flat plates with five strips, and the lift's pulley a
## solid drum hanging in the air. The console has a sloped desk with keys, doors, vents and hooded screens; the baffles are
## ribbed sheets in a bolted frame; the pulley is a grooved, spoked wheel carried on two beams. Each piece keeps its node,
## material, size and place. Colliders, lights and the screens' glow are untouched.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-bank548") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")

## The gallery's screen bank as mast_build.gd made it: cabinet, top, then a frame and a glass per screen, and ball buttons.
static func console(bank: Node3D, teal: Material, steel: Material) -> void:
	if not ON: return
	var button: Mesh = K511._lathe([Vector2(0, 0.024), Vector2(0.018, 0.021), Vector2(0.03, 0.01), Vector2(0.032, 0.0), Vector2(0.032, -0.03), Vector2(0, -0.03)])
	for c in bank.get_children():
		var mi := c as MeshInstance3D
		if mi == null: continue
		if mi.mesh is SphereMesh: mi.mesh = button; mi.position.y = 1.18; continue
		if mi.has_meta("y0"):      # the bar graph hung out under its screen: up onto the glass, tilted with it
			mi.set_meta("y0", 1.72); mi.set_meta("h", 0.38); mi.position = Vector3(mi.position.x, 1.72, 0.12); mi.scale.y = 0.38; mi.rotation.x = -0.25
		elif mi.scale.is_equal_approx(Vector3(3.0, 1.1, 0.8)): _swap(mi, _cabinet())
		elif mi.scale.is_equal_approx(Vector3(3.1, 0.08, 0.95)): _swap(mi, _desk())
		elif mi.material_override == steel and mi.scale.is_equal_approx(Vector3(0.92, 0.72, 0.18)): _swap(mi, _hood())

## One wind baffle, standing on the catwalk: sheet, five strips, hazard cap.
static func baffle(b: Node3D, teal: Material, steel: Material) -> void:
	if not ON: return
	var first := true
	for c in b.get_children():
		var mi := c as MeshInstance3D
		if mi == null: continue
		if mi.material_override == teal: _swap(mi, _sheet())
		elif mi.material_override == steel:
			if first: _swap(mi, _frame(mi.position))
			else: mi.queue_free()
			first = false
		else:
			var st := J535._tool(); J535._box(st, mi.scale, Vector3.ZERO, 0.02); _swap(mi, st.commit())

## The lift's wheel. `wheel` lies with its own Y along the axle; the beams go across the shaft's top ring.
static func pulley(wheel: MeshInstance3D, steel: Material) -> void:
	if not ON: return
	var st := J535._tool()
	J535._put(st, K511._lathe([Vector2(0.49, 0.12), Vector2(0.6, 0.12), Vector2(0.62, 0.1), Vector2(0.62, 0.07), Vector2(0.56, 0.03), Vector2(0.55, 0.0), Vector2(0.56, -0.03), Vector2(0.62, -0.07),
		Vector2(0.62, -0.1), Vector2(0.6, -0.12), Vector2(0.49, -0.12), Vector2(0.47, -0.09), Vector2(0.47, 0.09), Vector2(0.49, 0.12)]))
	J535._put(st, K511.tube(0.13, 0.13, 0.3))
	for i in 6:
		var d := Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6))
		J535._rod(st, d * 0.1, d * 0.49, 0.042)
	wheel.mesh = st.commit()
	var fr := J535._tool()
	J535._put(fr, K511.tube(0.055, 0.055, 0.86))
	for s: float in [-1.0, 1.0]:      # wheel space: y along the axle, z down
		J535._box(fr, Vector3(4.2, 0.1, 0.2), Vector3(0, s * 0.33, 0.5), 0.015)
		for e: float in [-1.0, 1.0]: J535._rod(fr, Vector3(e * 0.42, s * 0.33, 0.42), Vector3(e * 0.08, s * 0.33, 0.02), 0.04)
		J535._box(fr, Vector3(0.26, 0.12, 0.24), Vector3(0, s * 0.33, 0), 0.03)
		J535._box(fr, Vector3(1.0, 0.13, 0.05), Vector3(0, s * 0.33, 0.39), 0.012)
		for x: float in [-0.4, -0.2, 0.2, 0.4]: D505._add_bolt(fr, Vector3(x, s * 0.395, 0.5), 0.022, 0.014, Vector3(0, s, 0))
	J535._mesh(wheel, fr.commit(), steel)

static func _swap(mi: MeshInstance3D, m: Mesh) -> void:
	mi.mesh = m; mi.scale = Vector3.ONE

## Cabinet, 3.0 x 1.1 x 0.8 round its middle: toe space, body, three raised doors.
static func _cabinet() -> Mesh:
	var st := J535._tool()
	J535._box(st, Vector3(2.9, 0.12, 0.66), Vector3(0, -0.49, -0.03), 0.01)
	J535._box(st, Vector3(3.0, 0.98, 0.76), Vector3(0, 0.06, -0.02), 0.03)
	for i in 3:
		J535._box(st, Vector3(0.92, 0.84, 0.03), Vector3(i - 1.0, 0.04, 0.37), 0.014)
		J535._box(st, Vector3(0.76, 0.34, 0.02), Vector3(i - 1.0, -0.12, 0.388), 0.012)
	for s: float in [-1.0, 1.0]: J535._box(st, Vector3(0.03, 0.8, 0.6), Vector3(s * 1.5, 0.06, -0.02), 0.012)
	return st.commit()

## The top, 3.1 x 0.08 x 0.95 round (0, 1.12, 0.12) in the bank: slab, a sloped key panel per screen, collars under the
## buttons, and the doors' vents, handles and hinges.
static func _desk() -> Mesh:
	var st := J535._tool()
	J535._box(st, Vector3(3.1, 0.08, 0.95), Vector3.ZERO, 0.025)
	for i in 3:
		var x := i - 1.0
		for k in 5: J535._put(st, K511.tube(0.043, 0.05, 0.02), Vector3(x - 0.3 + k * 0.15, 0.045, 0.28))
		for r in 3:
			for k in 9: J535._box(st, Vector3(0.056, 0.03, 0.045), Vector3(x - 0.28 + k * 0.07, 0.048 + (2 - r) * 0.006, 0.08 + r * 0.056), 0.008)
		for k in 5: J535._box(st, Vector3(0.6, 0.022, 0.03), Vector3(x, -0.36 - k * 0.045, 0.275), 0.006)
		J535._rod(st, Vector3(x + 0.38, -0.66, 0.315), Vector3(x + 0.38, -0.5, 0.315), 0.011)
		for y: float in [-0.66, -0.5]: J535._rod(st, Vector3(x + 0.38, y, 0.26), Vector3(x + 0.38, y, 0.318), 0.009)
		for y: float in [-0.3, -0.86]: J535._put(st, K511.tube(0.016, 0.016, 0.09), Vector3(x - 0.46, y, 0.27))
	for s: float in [-1.0, 1.0]:      # a grab bar at each end of the desk
		J535._rod(st, Vector3(s * 1.5, 0.03, -0.2), Vector3(s * 1.5, 0.13, -0.2), 0.014); J535._rod(st, Vector3(s * 1.5, 0.03, 0.3), Vector3(s * 1.5, 0.13, 0.3), 0.014)
		J535._rod(st, Vector3(s * 1.5, 0.13, -0.2), Vector3(s * 1.5, 0.13, 0.3), 0.016)
	return st.commit()

## A screen's case, 0.92 x 0.72 x 0.18 round its middle: back shell, four-sided bezel round the glass, a rain hood, foot.
static func _hood() -> Mesh:
	var st := J535._tool()
	J535._box(st, Vector3(0.9, 0.7, 0.15), Vector3(0, 0, -0.015), 0.03)
	J535._box(st, Vector3(0.6, 0.46, 0.1), Vector3(0, 0, -0.12), 0.04)
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.055, 0.72, 0.09), Vector3(s * 0.4325, 0, 0.085), 0.014)
		J535._box(st, Vector3(0.92, 0.055, 0.09), Vector3(0, s * 0.3325, 0.085), 0.014)
	J535._box(st, Vector3(0.93, 0.025, 0.19), Vector3(0, 0.36, 0.15), 0.008)
	J535._rod(st, Vector3(0, -0.2, -0.1), Vector3(0, -0.6, -0.04), 0.05); J535._put(st, K511.tube(0.12, 0.14, 0.03), Vector3(0, -0.58, -0.04))
	return st.commit()

## The baffle's sheet, 1.5 x 2.4 round its middle: folded into upright ribs, both sides alike.
static func _sheet() -> Mesh:
	var st := J535._tool(); var line: Array = []
	for i in 10:
		var x := -0.7 + i * 0.14
		line.append_array([[x, -0.028], [x + 0.045, -0.028], [x + 0.07, 0.028], [x + 0.115, 0.028]])
	line.append([0.7, -0.028])
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1]); var b := Vector2(line[i + 1][0], line[i + 1][1]); var n := Vector3(a.y - b.y, 0, b.x - a.x)
		for s: float in [-1.0, 1.0]:
			var o := Vector3(0, 0, 0.007 * s)
			J535._face(st, [Vector3(a.x, -1.12, a.y) + o, Vector3(b.x, -1.12, b.y) + o, Vector3(b.x, 1.14, b.y) + o, Vector3(a.x, 1.14, a.y) + o], n * s)
	return st.commit()

## Its frame in one piece, round `at` (the first strip's place): posts on foot plates, rails, bolts.
static func _frame(at: Vector3) -> Mesh:
	var st := J535._tool(); var mid := Vector3(0, 1.2, 0) - at
	for s: float in [-1.0, 1.0]:
		J535._box(st, Vector3(0.08, 2.36, 0.12), mid + Vector3(s * 0.71, 0, 0), 0.015)
		J535._box(st, Vector3(0.2, 0.025, 0.24), mid + Vector3(s * 0.71, -1.185, 0), 0.008)
		for z: float in [-0.09, 0.09]: D505._add_bolt(st, mid + Vector3(s * 0.71, -1.172, z), 0.018, 0.014, Vector3.UP)
	for y: float in [-1.1, -0.36, 0.38, 1.12]:
		for s: float in [-1.0, 1.0]:
			J535._box(st, Vector3(1.38, 0.07, 0.022), mid + Vector3(0, y, s * 0.046), 0.008)
			for x: float in [-0.56, -0.28, 0.0, 0.28, 0.56]: D505._add_bolt(st, mid + Vector3(x, y, s * 0.057), 0.016, 0.01, Vector3(0, 0, s))
	return st.commit()
