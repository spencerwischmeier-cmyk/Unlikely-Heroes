extends RefCounted
## ring559 (`--no-ring559` = off, PC only): what players follow and stand on in the side jobs, City Runs and at the turbines.
## The systems (side_jobs.gd, roam496.gd, sky_zones.gd) build these from plain tubes, discs and boxes; this gives the same nodes
## finer shapes: ring gates with a round tube held in eight steel clamps, start pads with a lit tread and a bolted rim, a
## stopwatch token with a crown, tapered hands and hour marks, the Sorting Works' press stamps and arrows, the lamp cables
## that lead up the mast's turbines. Only `mesh` changes on nodes the game knows, so places, sizes, colours, lit states, motion
## and timing stay theirs; added metal hangs below those nodes. Pieces are told apart by the shape and size they were built with.
const Device := preload("res://scripts/device.gd")
const B := preload("res://scripts/level/life513/life513.gd")
const F := preload("res://scripts/level/find526/find526.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ring559")
static var _kept := {}                    # finished meshes by name: a run hangs up to a dozen gates of the same size
static var _steel: StandardMaterial3D
const DARK := Color(0.14, 0.16, 0.19)
const EDGE := Color(0.34, 0.37, 0.42)

static func on() -> bool:
	return ON and not Device.lite()

## the systems build after the level, and a City Run hangs its gates when it starts: follow what they add
static func watch(L: Node) -> void:
	# ring604: defer by instance id, not the node: a child freed before the deferred call ran made the engine fail to
	# pass it ("Cannot convert argument 1 from Object to Object", once per load). `--no-ring604` = the old call.
	if _args_has("--no-ring604"): L.child_entered_tree.connect(func(n: Node): _seen.call_deferred(n))
	else: L.child_entered_tree.connect(func(n: Node): _seen_id.call_deferred(n.get_instance_id()))
	for n in L.get_children(): _seen(n)

static func _args_has(a: String) -> bool:
	return OS.get_cmdline_user_args().has(a)

static func _seen_id(id: int) -> void:
	var n := instance_from_id(id) as Node
	if n: _seen(n)

static func _dress_id(id: int) -> void:
	var n := instance_from_id(id) as Node
	if n: _dress(n)

static func _seen(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree(): return
	if n.name == &"SideJobs":
		if _args_has("--no-ring604"): n.child_entered_tree.connect(func(c: Node): _dress.call_deferred(c))
		else: n.child_entered_tree.connect(func(c: Node): _dress_id.call_deferred(c.get_instance_id()))
		for c in n.get_children(): _dress(c)
		_gate(2.4)                           # the City Runs' size, ready before the first run hangs its gates
	elif n.name.begins_with("SkyTurbineRun"): _cable_run(n)
	elif n.name == &"SkyBreakerRings":
		var t := (n as MultiMeshInstance3D).multimesh.mesh as TorusMesh
		if t: (n as MultiMeshInstance3D).multimesh.mesh = _torus(t.inner_radius, t.outer_radius, 96, 6)

static func _dress(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree(): return
	for c in n.get_children():
		if c is MeshInstance3D: _swap(c)
		elif c is Node3D: for d in c.get_children(): if d is MeshInstance3D: _swap(d)

static func _swap(mi: MeshInstance3D) -> void:
	var m := mi.mesh
	if m is TorusMesh:
		if m.outer_radius > 1.5:
			_metal(mi, _gate(m.outer_radius)); mi.mesh = _torus(m.inner_radius, m.outer_radius, 96, 16)
		elif is_equal_approx(m.outer_radius, 0.46):
			_metal(mi, _made("marks", _marks)); mi.mesh = _torus(0.34, 0.46, 56, 14)
	elif m is CylinderMesh:
		if _is(m, 1.2, 0.04):
			mi.mesh = _made("tread", _tread)
			if mi.get_parent().get_child(0) == mi: _metal(mi, _made("rim", _rim.bind(true)))        # its foot belongs to the level: hide its corners
			else: _metal(mi, _made("bed", _rim.bind(false)))
		elif _is(m, 1.45, 0.1): mi.mesh = _made("foot", func(): _foot(1.35, 1.45, 0.1))
		elif _is(m, 0.08, 0.12) and mi.position.y > 0.5: mi.mesh = _made("crown", _crown)
		elif _is(m, 1.05, 0.12): mi.mesh = _made("stamp_foot", func(): _foot(1.0, 1.05, 0.12)); _metal(mi, _made("stamp_bolts", _bolts))
		elif _is(m, 0.8, 0.06): mi.mesh = _made("stamp", _stamp)
		elif _is(m, 0.95, 0.02): mi.mesh = _made("stamp_lit", func(): F._tube(0.95, 0.95, 0.02, Transform3D.IDENTITY, Color.WHITE, 64))
	elif m is BoxMesh:
		if m.size.is_equal_approx(Vector3(0.06, 0.3, 0.06)): mi.mesh = _made("hand", func(): _hand(0.3))
		elif m.size.is_equal_approx(Vector3(0.2, 0.06, 0.06)): mi.mesh = _made("hand2", func(): _hand(0.2, Basis(Vector3.BACK, -PI * 0.5)))
		elif m.size.is_equal_approx(Vector3(0.9, 0.02, 0.18)): mi.mesh = _made("slot", _slot)
	elif m is PrismMesh: mi.mesh = _made("arrow%s" % m.size, func(): _arrow(m.size))

static func _is(m: CylinderMesh, r: float, h: float) -> bool:
	return is_equal_approx(m.bottom_radius, r) and is_equal_approx(m.height, h)

# ---------------------------------------------------------------- building
static func _made(key: String, f: Callable) -> Mesh:
	if not _kept.has(key):
		_kept[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("r559 " + key, func() -> Mesh: F._begin(); f.call(); return F._end())   # load614: kept on disk
	return _kept[key]

static func _torus(inner: float, outer: float, seg: int, sides: int) -> Mesh:
	var key := "torus %s %s" % [inner, outer]
	if not _kept.has(key):
		var t := TorusMesh.new(); t.inner_radius = inner; t.outer_radius = outer; t.rings = seg; t.ring_segments = sides; _kept[key] = t
	return _kept[key]

## bare metal that rides on a lit piece
static func _metal(on_it: MeshInstance3D, m: Mesh) -> void:
	if _steel == null:
		_steel = StandardMaterial3D.new(); _steel.metallic = 0.55; _steel.roughness = 0.42
		_steel.vertex_color_use_as_albedo = true; _steel.vertex_color_is_srgb = true
	var mi := MeshInstance3D.new(); mi.name = "Ring559"; mi.mesh = m; mi.material_override = _steel
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; on_it.add_child(mi)

## eight clamps round a gate's tube (axis up, like the tube itself), each a two-part collar with a bolted ear on the outside
static func _gate(r: float) -> Mesh:
	return _made("gate %s" % r, func():
		var mid := r * 0.93; var t := r * 0.07
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			for s in [-1.0, 1.0]: _collar(mid, t + 0.022, a + s * 0.036, 0.026, DARK)
			_collar(mid, t + 0.012, a, 0.02, EDGE)
			var out := Vector3(cos(a), 0, sin(a)); var b := Basis(out.cross(Vector3.UP), Vector3.UP, -out)
			var ear := Transform3D(b, out * (r + 0.05))
			B._box(Vector3(0.05, 0.13, 0.1), ear, DARK)
			for y in [-0.035, 0.035]: B._cyl(0.017, 0.085, ear * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, y, -0.012)), EDGE))

## a short sleeve round the tube at angle `a`, `half` rad to each side, with a rounded edge and closed ends
static func _collar(mid: float, t: float, a: float, half: float, col: Color) -> void:
	var prof := [[-1.0, t - 0.03, col.darkened(0.3)], [-1.0, t - 0.006, col], [-0.8, t, col.lightened(0.12)], [0.8, t, col.lightened(0.12)], [1.0, t - 0.006, col], [1.0, t - 0.03, col.darkened(0.3)]]
	var at := func(u: float, v: float) -> Vector3:
		var p: Array = prof[roundi(v * 5.0)]; var g: float = a + half * float(p[0]); var w := -TAU * u
		return Vector3(cos(g), 0, sin(g)) * (mid + cos(w) * float(p[1])) + Vector3(0, sin(w) * float(p[1]), 0)
	var tone := func(_u: float, v: float) -> Color: return prof[roundi(v * 5.0)][2]
	F._skin(at, tone, 18, 5)

## a start pad's lit face: a hub and two rings of plates, the same disc cut by narrow grooves, each plate with a bevelled edge
static func _tread() -> void:
	F._tube(0.34, 0.34, 0.04, Transform3D.IDENTITY, Color.WHITE, 40)
	for ring in [[0.38, 0.755, 8], [0.795, 1.2, 12]]:
		var n: int = ring[2]
		for k in n:
			var a0 := TAU * k / n; var a1 := TAU * (k + 1) / n
			_plate(ring[0], ring[1], a0, a1, 0.02)

static func _plate(r0: float, r1: float, a0: float, a1: float, gap: float) -> void:
	var seg := 6; var y := 0.02; var bv := 0.012
	var at := func(r: float, f: float, h: float, inset: float) -> Vector3:
		var g := (gap + inset) / r; var a := lerpf(a0 + g, a1 - g, f)
		return Vector3(cos(a) * r, h, sin(a) * r)
	for i in seg:
		var f0 := float(i) / seg; var f1 := float(i + 1) / seg
		var t := [at.call(r0 + bv, f0, y, bv), at.call(r1 - bv, f0, y, bv), at.call(r1 - bv, f1, y, bv), at.call(r0 + bv, f1, y, bv)]
		_flat(t[0], t[1], t[2], t[3], Vector3.UP)
		_flat(t[1], at.call(r1, f0, y - bv, 0.0), at.call(r1, f1, y - bv, 0.0), t[2], Vector3(t[1].x, 1.2, t[1].z))
		_flat(t[0], at.call(r0, f0, y - bv, 0.0), at.call(r0, f1, y - bv, 0.0), t[3], Vector3(-t[1].x, 1.2, -t[1].z))
	for e in [0.0, 1.0]:
		var p: Vector3 = at.call(r0 + bv, e, y, bv); var q: Vector3 = at.call(r1 - bv, e, y, bv)
		var side := (q - p).cross(Vector3.UP).normalized() * (-1.0 if e == 0.0 else 1.0)
		if side.dot((at.call(r1, e, 0.0, 0.0) as Vector3) - Vector3(q.x, 0.0, q.z)) < 0.0: side = -side
		_flat(p, at.call(r0, e, y - bv, 0.0), at.call(r1, e, y - bv, 0.0), q, side + Vector3.UP)

## one flat four-cornered face, turned to look along `out`
static func _flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, col := Color.WHITE) -> void:
	var n := (b - a).cross(c - a) + (c - a).cross(d - a)
	var p := [a, b, c, a, c, d]
	if n.dot(out) > 0.0: p.reverse()          # front faces are clockwise
	else: n = -n
	n = n.normalized()
	for v in p: B._v.append(v); B._n.append(n); B._c.append(col)

## the pad's metal: the dark bed under the plates, and a bolted rim over the foot's corners when the level drew the foot
static func _rim(rim: bool) -> void:
	B._lathe([[1.22, 0.004, 0.0, 1.0, DARK.darkened(0.5)], [0.0, 0.004, 0.0, 1.0, DARK.darkened(0.5)]], Transform3D.IDENTITY, 64)
	var top := 0.024 if rim else 0.02
	var prof := [[1.212, 0.0, -1.0, 0.0, DARK], [1.212, top - 0.008, -0.8, 0.5, EDGE], [1.22, top, 0.0, 1.0, EDGE], [1.33, top, 0.0, 1.0, DARK.lightened(0.08)], [1.36, top - 0.02, 0.7, 0.7, EDGE]]
	if rim: prof += [[1.462, -0.105, 1.0, 0.45, DARK], [1.462, -0.118, 1.0, 0.0, DARK.darkened(0.3)]]
	prof.reverse()                            # the lathe wants the outside from the bottom up
	B._lathe(prof, Transform3D.IDENTITY, 72)
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		F._stud(Vector2(0.024, 0.024), 0.014, Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 1.275, top, sin(a) * 1.275)), EDGE.lightened(0.1))

static func _foot(r0: float, r1: float, h: float) -> void:
	var y := h * 0.5
	B._lathe([[r1, -y, 1.0, 0.0, Color.WHITE], [r1, -y + 0.02, 1.0, 0.1, Color.WHITE], [r0 + 0.012, y - 0.016, 1.0, 0.4, Color.WHITE], [r0 - 0.008, y, 0.3, 1.0, Color.WHITE],
		[r0 - 0.03, y, 0.0, 1.0, Color.WHITE], [0.0, y, 0.0, 1.0, Color.WHITE]], Transform3D.IDENTITY, 72)

static func _bolts() -> void:
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		F._stud(Vector2(0.02, 0.02), 0.012, Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.973, 0.06, sin(a) * 0.973)), EDGE)

# ---------------------------------------------------------------- the stopwatch over a pad
static func _crown() -> void:
	var prof := [[0.03, -0.09, 1.0, 0.0, Color.WHITE], [0.03, -0.055, 1.0, 0.0, Color.WHITE], [0.07, -0.05, 0.4, -0.9, Color.WHITE], [0.08, -0.04, 1.0, 0.0, Color.WHITE],
		[0.08, 0.045, 1.0, 0.0, Color.WHITE], [0.07, 0.06, 0.5, 0.9, Color.WHITE], [0.0, 0.06, 0.0, 1.0, Color.WHITE]]
	B._lathe(prof, Transform3D.IDENTITY, 24)
	for k in 12:
		var a := TAU * k / 12.0
		B._box(Vector3(0.014, 0.075, 0.014), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.08, 0.003, sin(a) * 0.08)), Color.WHITE)

## hour marks inside the case and the pin the hands turn on (the case lies flat in its own frame)
static func _marks() -> void:
	var w := Color(0.86, 0.87, 0.88)
	for k in 12:
		var a := TAU * k / 12.0; var l := 0.07 if k % 3 == 0 else 0.04
		B._box(Vector3(l, 0.03, 0.026 if k % 3 == 0 else 0.014), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * (0.348 - l * 0.5)), w)
	B._cyl(0.034, 0.075, Transform3D.IDENTITY, EDGE)

## a tapered hand along +y, `l` long, centred like the bar it replaces
static func _hand(l: float, b := Basis.IDENTITY) -> void:
	_extrude([Vector2(-0.03, -l * 0.5), Vector2(0.03, -l * 0.5), Vector2(0.022, l * 0.5 - 0.05), Vector2(0.0, l * 0.5), Vector2(-0.022, l * 0.5 - 0.05)], 0.05, 0.01, b)

## a flat piece `d` thick with a bevel all round; `poly` runs counter-clockwise seen from +z
static func _extrude(poly: Array, d: float, bv: float, b := Basis.IDENTITY) -> void:
	var n := poly.size(); var inn := []
	for i in n:
		var p: Vector2 = poly[i]; var e0 := (p - (poly[(i + n - 1) % n] as Vector2)).normalized(); var e1 := ((poly[(i + 1) % n] as Vector2) - p).normalized()
		var n0 := Vector2(-e0.y, e0.x); var n1 := Vector2(-e1.y, e1.x)
		inn.append(p + (n0 + n1) * bv / maxf(1.0 + n0.dot(n1), 0.35))
	for i in n:
		var j := (i + 1) % n; var p: Vector2 = poly[i]; var q: Vector2 = poly[j]; var e := q - p; var o := Vector3(e.y, -e.x, 0).normalized()
		_flat(b * Vector3(p.x, p.y, -d * 0.5 + bv), b * Vector3(q.x, q.y, -d * 0.5 + bv), b * Vector3(q.x, q.y, d * 0.5 - bv), b * Vector3(p.x, p.y, d * 0.5 - bv), b * o)
		for s in [-1.0, 1.0]:
			var z: float = s * d * 0.5; var out: Vector3 = b * Vector3(0, 0, s)
			_flat(b * Vector3(p.x, p.y, z - s * bv), b * Vector3(q.x, q.y, z - s * bv), b * Vector3(inn[j].x, inn[j].y, z), b * Vector3(inn[i].x, inn[i].y, z), b * o + out)
			if i > 0 and i < n - 1: _flat(b * Vector3(inn[0].x, inn[0].y, z), b * Vector3(inn[i].x, inn[i].y, z), b * Vector3(inn[j].x, inn[j].y, z), b * Vector3(inn[j].x, inn[j].y, z), out)

# ---------------------------------------------------------------- the press stamps
static func _stamp() -> void:
	var g := Color.WHITE
	B._lathe([[0.8, -0.03, 1.0, 0.0, g], [0.8, 0.012, 1.0, 0.1, g], [0.782, 0.03, 0.4, 0.9, g], [0.70, 0.03, 0.0, 1.0, g], [0.688, 0.018, 0.6, 0.8, g], [0.655, 0.018, 0.0, 1.0, g],
		[0.643, 0.03, -0.6, 0.8, g], [0.62, 0.03, 0.0, 1.0, g], [0.0, 0.03, 0.0, 1.0, g]], Transform3D.IDENTITY, 64)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		F._stud(Vector2(0.026, 0.026), 0.016, Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.742, 0.03, sin(a) * 0.742)), g)

static func _slot() -> void:
	var p := []
	for s in [1.0, -1.0]:
		for k in 9:
			var a := -PI * 0.5 + PI * k / 8.0
			p.append(Vector2(s * (0.36 + cos(a) * 0.09), s * sin(a) * 0.09))
	_extrude(p, 0.02, 0.006, Basis(Vector3.RIGHT, -PI * 0.5))

## the arrowhead over a stamp: the same wedge with rounded corners and a bevel
static func _arrow(s: Vector3) -> void:
	var c := [Vector2(-s.x * 0.5, -s.y * 0.5), Vector2(s.x * 0.5, -s.y * 0.5), Vector2(0.0, s.y * 0.5)]; var p := []
	for i in 3:
		var at: Vector2 = c[i]; var f: Vector2 = at + (c[(i + 2) % 3] - at).normalized() * 0.09; var t: Vector2 = at + (c[(i + 1) % 3] - at).normalized() * 0.09
		for k in 6: p.append(f.lerp(at, k / 5.0).lerp(at.lerp(t, k / 5.0), k / 5.0))
	_extrude(p, s.z, 0.035)

# ---------------------------------------------------------------- the lamp cables up the turbines
## `run` holds the floor bar, the bar up the tower and one batch of lamps. The bars become a ribbed cable cover with saddles,
## the lamps a round lens in a dark socket that faces away from what it is fixed to.
static func _cable_run(run: Node) -> void:
	var lamps: MultiMeshInstance3D; var bars := []
	for c in run.get_children():
		if c is MultiMeshInstance3D: lamps = c
		elif c is MeshInstance3D: bars.append(c)
	if lamps == null or bars.size() != 2: return
	var mm := lamps.multimesh; var gap := 0.55
	var pts: Array[Vector3] = []
	for i in mm.instance_count: pts.append(mm.get_instance_transform(i).origin)
	if pts.size() > 1: gap = pts[0].distance_to(pts[1])
	if gap < 0.1: return                         # a headless run can't read a batch back
	var up_dir := Vector3.FORWARD
	for k in 2:
		var bar: MeshInstance3D = bars[k]; var s := bar.global_basis.get_scale(); var o := bar.global_basis.orthonormalized()
		if k == 1: up_dir = -o.z                    # the tower bar's lamps stand off it, toward the breaker
		var long: float = s.z if k == 0 else s.y
		var m := _made("cable %d %.3f" % [k, long], func(): _cable(long, gap, k == 1))
		bar.mesh = m; bar.global_transform = Transform3D(o, bar.global_position)
	mm.mesh = _made("lens", _lens)
	for i in pts.size():
		if absf(pts[i].y - pts[0].y) > 0.05 and i > 0:
			mm.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, up_dir)), pts[i]))

static func _cable(l: float, gap: float, upright: bool) -> void:
	# built along +z with its back at -y, then stood up for the tower
	var xf := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO) if upright else Transform3D.IDENTITY
	var c := Color.WHITE
	var pr := [Vector2(-0.045, -0.04), Vector2(-0.045, 0.0), Vector2(-0.034, 0.026), Vector2(-0.012, 0.034), Vector2(-0.004, 0.024), Vector2(0.004, 0.024), Vector2(0.012, 0.034), Vector2(0.034, 0.026), Vector2(0.045, 0.0), Vector2(0.045, -0.04)]
	for i in pr.size() - 1:
		var p: Vector2 = pr[i]; var q: Vector2 = pr[i + 1]; var o := Vector3(-(q - p).y, (q - p).x, 0)
		_flat(xf * Vector3(p.x, p.y, -l * 0.5), xf * Vector3(q.x, q.y, -l * 0.5), xf * Vector3(q.x, q.y, l * 0.5), xf * Vector3(p.x, p.y, l * 0.5), xf.basis * o, c)
	var z := -l * 0.5 + gap * 0.5
	while z < l * 0.5:
		B._box(Vector3(0.115, 0.018, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.036, z)), c)
		for s in [-1.0, 1.0]: B._box(Vector3(0.03, 0.08, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.058, -0.002, z)), c)
		z += gap * 2.0

## the lamps' colour comes from the system (lit, off, charging); this only darkens the socket and shades the glass a little
static func _lens() -> void:
	var d := Color(0.16, 0.16, 0.17); var e := Color(0.8, 0.8, 0.8)
	B._lathe([[0.076, -0.04, 1.0, 0.0, d], [0.076, 0.004, 1.0, 0.0, d], [0.066, 0.014, 0.4, 0.9, d.lightened(0.2)], [0.066, 0.014, 1.0, 0.1, e], [0.075, 0.03, 1.0, 0.1, e], [0.07, 0.055, 0.9, 0.5, Color(0.92, 0.92, 0.92)],
		[0.05, 0.078, 0.6, 0.8, Color.WHITE], [0.025, 0.088, 0.3, 0.95, Color.WHITE], [0.0, 0.09, 0.0, 1.0, Color.WHITE]], Transform3D.IDENTITY, 20)
