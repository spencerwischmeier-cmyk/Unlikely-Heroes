extends RefCounted
## jib535 (`--no-jib535` leaves it out; PC only): the Junkyard's magnet crane had an arm of solid yellow bars, a box for a
## cab and a car made of two boxes on its magnet; the rocks floating round the yard were seven-sided cones with a glowing
## ball stuck on the point, and the gulls over the heap plain boxes. The arm is now an open lattice, the cab has a frame,
## glass and rails, the magnet a ribbed drum, the car a crushed hatchback, the rocks are craggy with a small engine under
## them, and the gulls have bodies, tails and bent wings. Same places, sizes, colours, motion and colliders.
const WING := [[-0.55, -0.15, 0.17, 0.0, 0.03], [-0.25, -0.2, 0.15, 0.05, 0.028], [0.0, -0.19, 0.12, 0.08, 0.022], [0.3, -0.1, 0.13, 0.05, 0.014], [0.55, 0.1, 0.16, -0.01, 0.004]]      # x, leading edge, trailing edge, height, half thickness
static var ON: bool = not OS.get_cmdline_user_args().has("--no-jib535") and preload("res://scripts/device.gd").tier() == "pc"
const G1123 := preload("res://scripts/level/g1123/g1123.gd")
const D505 := preload("res://scripts/level/debris505/debris505.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const R95 := preload("res://scripts/level/rock95/islets.gd")
static var _kept := {}

## Swaps the bare parts of the crane (`jib` turns, `hook` sways, `car` bobs under it) for shaped ones.
static func crane(jib: Node3D, hook: Node3D, car: Node3D, yellow: Material, red: Material, red_light: Material) -> void:
	if not ON: return
	for p in [jib, hook, car]: _strip(p, p == car)
	var y := _tool(); var d := _tool(); var w := _tool()
	_truss(y, -8.5, 0.5, 9); _truss(y, 0.5, 3.5, 3)
	_box(y, Vector3(0.62, 0.62, 0.12), Vector3(0, 1.0, -8.52))
	# the cab: a rounded shell with pillars proud of the glass
	_box(y, Vector3(1.6, 0.62, 1.5), Vector3(0.9, 0.56, 0.6), 0.06); _box(y, Vector3(1.66, 0.16, 1.6), Vector3(0.9, 1.72, 0.6), 0.05)
	for x in [-0.74, 0.74]:
		for z in [-0.69, 0.69]: _box(y, Vector3(0.12, 0.9, 0.12), Vector3(0.9 + x, 1.25, 0.6 + z), 0.025)
	_box(d, Vector3(1.48, 0.86, 1.38), Vector3(0.9, 1.25, 0.62), 0.03)                       # the dark inside, behind the panes
	_box(w, Vector3(1.32, 0.62, 0.03), Vector3(0.9, 1.26, -0.085), 0.01)                      # lit front window, where it was
	for x in [-0.755, 0.755]: _box(w, Vector3(0.03, 0.5, 1.1), Vector3(0.9 + x, 1.3, 0.6), 0.01)
	for i in 3: _rod(d, Vector3(0.45 + i * 0.45, 0.93, -0.12), Vector3(0.45 + i * 0.45, 1.58, -0.12), 0.012)
	_put(d, K511._lathe([Vector2(0, 0.31), Vector2(0.7, 0.31), Vector2(0.74, 0.27), Vector2(0.74, 0.2), Vector2(0.9, 0.18), Vector2(0.92, 0.14), Vector2(0.92, 0.05), Vector2(0.86, 0.0), Vector2(0, 0)]))
	for i in 12: _put(d, K511.tube(0.035, 0.035, 0.04), Vector3(cos(TAU * i / 12) * 0.83, 0.2, sin(TAU * i / 12) * 0.83))
	for i in 4: _box(d, Vector3(1.4, 1.16, 0.23), Vector3(0, 0.6, 2.73 + i * 0.25), 0.04)     # stacked counterweights
	_rod(d, Vector3(-0.78, 0.8, 3.1), Vector3(0.78, 0.8, 3.1), 0.045)
	# trolley
	_box(d, Vector3(0.66, 0.16, 0.8), Vector3(0, 0.6, -6.4), 0.03)
	for x in [-0.31, 0.31]:
		for z in [-0.27, 0.27]: _wheel(d, Vector3(x, 0.74, -6.4 + z), 0.09, 0.06)
	_mesh(jib, y.commit(), yellow); _mesh(jib, d.commit(), JK.mat("dark")); _mesh(jib, w.commit(), JK.mat("window"))
	var g := _tool(); _rod(g, Vector3(0, 1.32, -8.5), Vector3(0, 1.32, 0.5), 0.05); _mesh(jib, g.commit(), _warm(jib))
	# magnet: a ribbed drum on a lug, its glowing edge a ring
	var m := _tool()
	_put(m, K511._lathe([Vector2(0, 0.26), Vector2(0.24, 0.26), Vector2(0.28, 0.22), Vector2(0.3, 0.14), Vector2(0.74, 0.1), Vector2(0.8, 0.05), Vector2(0.8, -0.02), Vector2(0.76, -0.04),
		Vector2(0.76, -0.09), Vector2(0.86, -0.11), Vector2(0.9, -0.15), Vector2(0.9, -0.2), Vector2(0.86, -0.225), Vector2(0, -0.225)]))
	for i in 12:
		var a := TAU * i / 12.0; var b: Mesh = D505.box(Vector3(0.44, 0.07, 0.05))
		m.append_from(b, 0, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 0.52 + Vector3(0, 0.14, 0)))
	_put(m, K511.tube(0.07, 0.09, 0.16), Vector3(0, 0.32, 0))
	_mesh(hook, m.commit(), JK.mat("dark"))
	var r := TorusMesh.new(); r.inner_radius = 0.76; r.outer_radius = 0.84; r.rings = 40; r.ring_segments = 10
	_mesh(hook, r, JK.mat("glow_orange")).position.y = -0.24
	var c := _tool()
	for i in 12:         # chain: links turned a quarter each
		var t := TorusMesh.new(); t.inner_radius = 0.028; t.outer_radius = 0.058; t.rings = 12; t.ring_segments = 6
		c.append_from(t, 0, Transform3D((Basis(Vector3.UP, PI / 2 * (i % 2)) * Basis(Vector3.RIGHT, PI / 2)).scaled_local(Vector3(1, 1, 1.9)), Vector3(0, 0.44 + i * 0.085, 0)))
	_rod(c, Vector3(0, 1.4, 0), Vector3(0, 4.0, 0), 0.03)
	_mesh(hook, c.commit(), JK.mat("chain"))
	_car(car, red, red_light)

## The wreck: 1.5 wide, 2.6 long, nose at -Z, in the space of the two boxes.
static func _car(car: Node3D, red: Material, red_light: Material) -> void:
	var low := _tool(); var top := _tool(); var dk := _tool(); var gl := _tool()
	_prism(low, [Vector2(-1.3, -0.3), Vector2(1.28, -0.3), Vector2(1.3, 0.02), Vector2(1.26, 0.28), Vector2(0.95, 0.35), Vector2(-0.45, 0.33), Vector2(-1.18, 0.2), Vector2(-1.3, 0.08)], 0.75, 0.75)
	_prism(top, [Vector2(-0.44, 0.3), Vector2(0.92, 0.32), Vector2(0.68, 0.6), Vector2(-0.08, 0.63)], 0.68, 0.54)
	_prism(dk, [Vector2(-0.33, 0.35), Vector2(0.8, 0.36), Vector2(0.62, 0.56), Vector2(-0.05, 0.585)], 0.69, 0.575)      # side windows, empty
	for x in [-0.38, 0.38]: _box(gl, Vector3(0.24, 0.1, 0.05), Vector3(x * 1.35, 0.08, -1.3), 0.02)
	_box(dk, Vector3(0.7, 0.12, 0.04), Vector3(0, 0.06, -1.3), 0.015)
	_box(dk, Vector3(1.56, 0.12, 0.12), Vector3(0, -0.2, -1.32), 0.04); _box(dk, Vector3(1.56, 0.12, 0.12), Vector3(0, -0.2, 1.31), 0.04)
	for p in [Vector3(-0.72, -0.28, 0.8), Vector3(0.72, -0.28, -0.8), Vector3(0.72, -0.28, 0.8), Vector3(-0.72, -0.28, -0.8)]: _wheel(dk, p, 0.36, 0.1)      # arches; one wheel is long gone
	_mesh(car, low.commit(), red); _mesh(car, top.commit(), red_light); _mesh(car, dk.commit(), JK.mat("dark")); _mesh(car, gl.commit(), JK.mat("chain"))

## A floating rock: `rock` and `top` were the cone and its lid (radius `r`, lid 0.4 high), `glow` the ball at the point.
static func islet(rock: MeshInstance3D, top: MeshInstance3D, glow: MeshInstance3D, r: float, n: int) -> void:
	if not ON: return
	var K := R95.MeshKit95.new(); var rng := RandomNumberGenerator.new(); rng.seed = 5350 + n
	var ts := [0.0, 0.14, 0.32, 0.5, 0.68, 0.86, 1.0]; var rings := []; var h := r * 1.6; var sides := 15
	for k in ts.size():
		var t: float = ts[k]; var ring := []
		var rr: float = lerpf(r, r * 0.2, pow(t, 0.85)) * (1.07 if k in [2, 4] else 0.97)
		for i in sides:
			var a := TAU * (i + rng.randf_range(-0.22, 0.22)) / sides; var q := rr * (1.0 if k == 0 else rng.randf_range(0.86, 1.1))
			ring.append(Vector3(cos(a) * q, h * (0.5 - t) + (0.0 if k in [0, 6] else rng.randf_range(-0.04, 0.04) * h), sin(a) * q))
		rings.append(ring)
	var stone := Color(0.27, 0.27, 0.32); var dark := Color(0.14, 0.15, 0.19)
	for k in ts.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			K.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], stone.lerp(dark, float(k) / ts.size()) * rng.randf_range(0.82, 1.12), Vector3(0, h * (0.5 - (ts[k] + ts[k + 1]) * 0.5), 0))
	for i in sides: K.tri(rings[6][i], rings[6][(i + 1) % sides], Vector3(0, -h * 0.5 - 0.02, 0), dark, Vector3.ZERO)
	rock.mesh = K.mesh()
	if not _kept.has("stone"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95; _kept["stone"] = m
	rock.material_override = _kept["stone"]
	if G1123.on("rocks"): rock.mesh = G1123.rock(r, n); rock.material_override = G1123.stone()      # g1123: layered rock
	top.mesh = K511._lathe([Vector2(0, 0.2), Vector2(r * 0.95 - 0.08, 0.2), Vector2(r * 0.95, 0.14), Vector2(r * 0.97, 0.02), Vector2(r * 1.03, -0.02), Vector2(r * 1.03, -0.14), Vector2(r * 0.99, -0.2), Vector2(0, -0.2)])
	if not _kept.has("bell"):
		var st := _tool()
		_put(st, K511._lathe([Vector2(0, 0.42), Vector2(0.24, 0.42), Vector2(0.27, 0.38), Vector2(0.27, 0.22), Vector2(0.21, 0.18), Vector2(0.24, 0.05), Vector2(0.33, -0.12), Vector2(0.4, -0.18), Vector2(0.4, -0.23),
			Vector2(0.36, -0.23), Vector2(0.28, -0.08), Vector2(0, -0.04)]))
		for i in 8: _put(st, K511.tube(0.025, 0.025, 0.05), Vector3(cos(TAU * i / 8) * 0.265, 0.3, sin(TAU * i / 8) * 0.265))
		_kept["bell"] = st.commit()
		_kept["burn"] = K511._lathe([Vector2(0, -0.04), Vector2(0.24, -0.05), Vector2(0.3, -0.13), Vector2(0.27, -0.24), Vector2(0.2, -0.38), Vector2(0.1, -0.52), Vector2(0, -0.6)])
	var b := _mesh(glow, _kept["bell"], JK.mat("dark")); b.name = "Bell535"
	glow.mesh = _kept["burn"]

## A gull: `body`, `beak` and the two wing boxes keep their nodes, so the flapping stays.
static func gull(body: MeshInstance3D, beak: MeshInstance3D, wings: Array) -> void:
	if not ON: return
	if not _kept.has("gull"):
		var st := _tool()
		var spin: Mesh = K511._lathe([Vector2(0, 0.42), Vector2(0.05, 0.4), Vector2(0.085, 0.34), Vector2(0.09, 0.27), Vector2(0.085, 0.2), Vector2(0.12, 0.08), Vector2(0.125, -0.05), Vector2(0.09, -0.2), Vector2(0.045, -0.31), Vector2(0, -0.35)])
		st.append_from(spin, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))           # head at -Z
		_fin(st, [Vector2(-0.04, 0.26), Vector2(0.04, 0.26), Vector2(0.14, 0.5), Vector2(0.0, 0.46), Vector2(-0.14, 0.5)], 0.012)
		_kept["gull"] = st.commit()
		_kept["beak"] = K511._lathe([Vector2(0, 0.09), Vector2(0.012, 0.075), Vector2(0.03, 0.0), Vector2(0.036, -0.05), Vector2(0, -0.05)])
		for s in [-1.0, 1.0]:
			var w := _tool()
			_wing(w, s)
			_kept["wing%d" % int(s)] = w.commit()
	body.mesh = _kept["gull"]
	beak.mesh = _kept["beak"]; beak.rotation.x = -PI / 2; beak.position.y -= 0.02
	for i in 2: (wings[i] as MeshInstance3D).mesh = _kept["wing%d" % (-1 if i == 0 else 1)]

# ---------------------------------------------------------------- parts
## One wing, 1.1 long about its middle, swept and thin at the tip.
static func _wing(st: SurfaceTool, s: float, line := WING) -> void:
	for i in line.size() - 1:
		var a: Array = line[i]; var b: Array = line[i + 1]
		for up in [1.0, -1.0]:
			var q := [Vector3(a[0] * s, a[3], a[1]), Vector3(b[0] * s, b[3], b[1]), Vector3(b[0] * s, b[3] + b[4] * up, lerpf(b[1], b[2], 0.35)), Vector3(a[0] * s, a[3] + a[4] * up, lerpf(a[1], a[2], 0.35))]
			var p := [q[3], q[2], Vector3(b[0] * s, b[3], b[2]), Vector3(a[0] * s, a[3], a[2])]
			_face(st, q, Vector3(0, up, -0.3 * up)); _face(st, p, Vector3(0, up, 0.1))

static func _fin(st: SurfaceTool, line: Array, thick: float) -> void:
	for s in [1.0, -1.0]:
		for i in range(1, line.size() - 1):
			_face(st, [Vector3(line[0].x, thick * s, line[0].y), Vector3(line[i].x, thick * s, line[i].y), Vector3(line[i + 1].x, thick * s, line[i + 1].y)], Vector3(0, s, 0))

## An open box girder along Z between z0 and z1, 0.5 square round y = 1, in the space of the solid bar.
static func _truss(st: SurfaceTool, z0: float, z1: float, bays: int) -> void:
	for x in [-0.215, 0.215]:
		for y in [-0.215, 0.215]: _box(st, Vector3(0.07, 0.07, z1 - z0), Vector3(x, 1.0 + y, (z0 + z1) * 0.5), 0.012)
	for i in bays + 1:
		var z := lerpf(z0 + 0.03, z1 - 0.03, float(i) / bays)
		for s in [-0.215, 0.215]:
			_box(st, Vector3(0.04, 0.43, 0.04), Vector3(s, 1.0, z), 0.008); _box(st, Vector3(0.43, 0.04, 0.04), Vector3(0, 1.0 + s, z), 0.008)
		if i == bays: break
		var zz := lerpf(z0 + 0.03, z1 - 0.03, float(i + 1) / bays); var f := 1.0 if i % 2 == 0 else -1.0
		for s in [-0.215, 0.215]:
			_rod(st, Vector3(s, 1.0 - 0.215 * f, z), Vector3(s, 1.0 + 0.215 * f, zz), 0.018); _rod(st, Vector3(-0.215 * f, 1.0 + s, z), Vector3(0.215 * f, 1.0 + s, zz), 0.018)

## A side view (z, y) pushed out to half widths `w0` at its lowest point and `w1` at its highest.
static func _prism(st: SurfaceTool, line: Array, w0: float, w1: float) -> void:
	var lo := 9.0; var hi := -9.0; var mid := Vector2.ZERO
	for p in line: lo = minf(lo, p.y); hi = maxf(hi, p.y); mid += p / line.size()
	var at := func(p: Vector2, s: float) -> Vector3: return Vector3(s * lerpf(w0, w1, (p.y - lo) / (hi - lo)), p.y, p.x)
	for i in line.size():
		var a: Vector2 = line[i]; var b: Vector2 = line[(i + 1) % line.size()]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		if out.dot((a + b) * 0.5 - mid) < 0.0: out = -out
		_face(st, [at.call(a, -1.0), at.call(b, -1.0), at.call(b, 1.0), at.call(a, 1.0)], Vector3(0, out.y, out.x))
		for s in [-1.0, 1.0]: _face(st, [at.call(mid, s), at.call(a, s), at.call(b, s)], Vector3(s, (w0 - w1) / (hi - lo), 0).normalized())

## A flat polygon facing `n` whichever way its corners run.
static func _face(st: SurfaceTool, q: Array, n: Vector3) -> void:
	var g: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
	if g.length() < 0.0000001 and q.size() > 3: g = (q[2] - q[0]).cross(q[3] - q[0])
	if g.length() < 0.0000001: return
	var flip := g.dot(n) > 0.0; var nn := (g if flip else -g).normalized()
	var one := _tool()
	for i in range(1, q.size() - 1):
		for k in ([0, i + 1, i] if flip else [0, i, i + 1]):
			one.set_normal(nn); one.set_uv(Vector2(q[k].x + q[k].y, q[k].z)); one.add_vertex(q[k])
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

static func _box(st: SurfaceTool, sz: Vector3, at: Vector3, bev := 0.02) -> void:
	var one := _tool(); D505._add_box(one, sz, Transform3D.IDENTITY, bev); one.index()
	st.append_from(one.commit(), 0, Transform3D(Basis.IDENTITY, at))

## A bolt head for a tool that holds joined parts: corners added loose there would belong to no triangle and never show.
static func _bolt(st: SurfaceTool, at: Vector3, r: float, hi: float, toward := Vector3.BACK) -> void:
	var one := _tool(); D505._add_bolt(one, at, r, hi, toward); one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

static func _wheel(st: SurfaceTool, at: Vector3, r: float, w: float) -> void:
	st.append_from(K511.tube(r, r, w), 0, Transform3D(Basis(Vector3.BACK, PI / 2), at))

static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, thick: float) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.FORWARD).normalized()
	var c := CylinderMesh.new(); c.top_radius = thick; c.bottom_radius = thick; c.height = a.distance_to(b); c.radial_segments = 8; c.rings = 1
	st.append_from(c, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

static func _put(st: SurfaceTool, part: Mesh, at := Vector3.ZERO) -> void:
	st.append_from(part, 0, Transform3D(Basis.IDENTITY, at))

static func _mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	mesh.set_meta("made556", true)      # junk556: the Junkyard's worn finish takes it
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; parent.add_child(mi); return mi

## Takes the bare parts off `p`: its own meshes, not the ones hanging under other nodes. The red tip light stays (it has
## its own guard), and so do the car's tyres.
static func _strip(p: Node3D, tyres: bool) -> void:
	for c in p.get_children():
		if not c is MeshInstance3D or c.has_meta("keep535"): continue
		if tyres and (c as MeshInstance3D).material_override == JK.mat("rubber"): continue
		p.remove_child(c); c.free()

static func _warm(n: Node) -> Material: return n.get_meta("warm535") as Material
