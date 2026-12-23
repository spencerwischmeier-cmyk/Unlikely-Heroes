extends RefCounted
## jobs500: the side jobs' own people and props hold up close. `--no-jobs500` = off.
##   MABBET  wore a plain yellow box as an apron, stuck through her chest and still while she moved. Her model already has
##           a proper apron painted and modelled on, so the box is gone (every platform).
##   CAMS    Grudd's snoop cams and
##   DRONE   the courier drone were bare boxes and cylinders. On the PC the same shapes are built with rounded edges and
##           the parts such a thing would have: a lens set back in its barrel, bolts, fins, a cable, motor pods, shaped
##           blades, a taped and strapped parcel. Same size, colours, lamps, places, hitboxes and movement.
## One mesh per material and moving part, so the draws stay about the same (cam 6 -> 7, one more with a pole; drone 19 -> 18).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-jobs500")
static var PC: bool = ON and Device.tier() == "pc"
static var _cache := {}

static func apron() -> bool: return not ON

## A snoop cam's look: the base and pole (pole height `h`) on `cam`, the head on `hd`. False = build the plain one.
static func cam(J: Node, c: Node3D, hd: Node3D, h: float) -> bool:
	if not PC: return false
	_draw_cam()
	_put(J, _cache.head, hd); _put(J, _cache.foot, c)
	if h > 0.0:
		var k := Shapes500.new()
		k.turn("dark", [[0.16, -h], [0.16, -h + 0.03], [0.15, -h + 0.04], [0.095, -h + 0.05], [0.08, -h + 0.1], [0.06, 0.0]], Transform3D.IDENTITY, 16)
		for y in [-h * 0.36, -h * 0.7]: k.turn("grey", [[0.066, y - 0.035], [0.084, y - 0.03], [0.084, y + 0.03], [0.066, y + 0.035]], Transform3D.IDENTITY, 16)
		_put(J, k.meshes(), c)
	_ball(J, 0.04, Vector3(0.12, 0.12, 0.31), hd)
	return true

## The courier drone's look on `d`. Returns its four rotors (they spin as before), [] = build the plain one.
static func drone(J: Node, d: Node3D) -> Array:
	if not PC: return []
	_draw_drone()
	_put(J, _cache.hull, d)
	_ball(J, 0.06, Vector3(0, 0.05, 0.37), d)
	var out: Array = []
	for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var r := Node3D.new(); r.position = Vector3(s.x * 0.6, 0.2, s.y * 0.5); d.add_child(r)
		_put(J, _cache.rotor, r)
		var b := MeshInstance3D.new(); b.mesh = _cache.disc; b.position.y = 0.062      # the blur of the blades: 38 degrees a frame reads as flicker alone
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.add_child(b)
		out.append(r)
	return out

## The shapes both share between jobs. first615 has them drawn with the level, so the first job to start does not wait for them.
static func draw_all() -> void:
	if PC: _draw_cam(); _draw_drone()

static func _draw_cam() -> void:
	if _cache.has("head"): return
	var k := Shapes500.new()
	k.box("orange", Vector3.ZERO, Vector3(0.36, 0.32, 0.6), 0.035)
	k.box("dark", Vector3(0, 0.19, -0.02), Vector3(0.4, 0.06, 0.66), 0.02)
	for z in [-0.2, -0.14, -0.08, -0.02]: k.box("dark", Vector3(0, 0.225, z), Vector3(0.24, 0.02, 0.03), 0.008)      # cooling ribs on the lid
	for sx in [-1.0, 1.0]:
		k.box("dark", Vector3(sx * 0.18, -0.01, -0.06), Vector3(0.016, 0.18, 0.3), 0.007)                          # side covers
		for dy in [-0.065, 0.065]:
			for dz in [-0.12, 0.12]: k.turn("grey", [[0.0, 0.014], [0.014, 0.014], [0.018, 0.008], [0.018, 0.0]], Transform3D(Basis(Vector3.BACK, -sx * PI / 2), Vector3(sx * 0.186, -0.01 + dy, -0.06 + dz)), 8)
	var fwd := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 0.29))      # turned shapes grow along +Z from here
	k.turn("dark", [[0.155, 0.0], [0.155, 0.025], [0.142, 0.035], [0.14, 0.12], [0.132, 0.14], [0.118, 0.14], [0.112, 0.13], [0.108, 0.06]], fwd, 28)
	k.turn("grey", [[0.109, 0.085], [0.1, 0.092], [0.09, 0.085], [0.088, 0.06]], fwd, 28)
	k.turn("lens", [[0.092, 0.062], [0.075, 0.08], [0.05, 0.094], [0.025, 0.101], [0.0, 0.103]], fwd, 28)
	k.turn("dark", [[0.052, 0.0], [0.052, 0.016], [0.044, 0.022], [0.036, 0.018]], Transform3D(fwd.basis, Vector3(0.12, 0.12, 0.295)), 14)
	k.turn("grey", [[0.05, -0.29], [0.05, -0.2], [0.075, -0.185], [0.085, -0.16], [0.075, -0.135], [0.0, -0.13]], Transform3D.IDENTITY, 16)      # neck and ball joint
	k.tube("dark", [Vector3(0.05, -0.06, -0.29), Vector3(0.06, -0.09, -0.36), Vector3(0.05, -0.19, -0.35), Vector3(0.03, -0.27, -0.22), Vector3(0.02, -0.31, -0.08)], 0.014)
	_cache.head = k.meshes()
	k = Shapes500.new()
	k.box("dark", Vector3(0, 0.06, 0), Vector3(0.4, 0.12, 0.4), 0.02)
	k.turn("grey", [[0.1, 0.115], [0.1, 0.13], [0.085, 0.145], [0.055, 0.15]], Transform3D.IDENTITY, 18)
	for sx in [-0.15, 0.15]:
		for sz in [-0.15, 0.15]: k.turn("grey", [[0.026, 0.118], [0.026, 0.132], [0.02, 0.138], [0.0, 0.138]], Transform3D(Basis.IDENTITY, Vector3(sx, 0, sz)), 6)
	_cache.foot = k.meshes()

static func _draw_drone() -> void:
	if _cache.has("hull"): return
	var k := Shapes500.new()
	k.box("orange", Vector3.ZERO, Vector3(0.9, 0.34, 0.7), 0.09, 4)
	k.box("dark", Vector3(0, 0.2, 0), Vector3(0.94, 0.1, 0.74), 0.045, 3)
	k.box("orange", Vector3(0, 0.25, -0.04), Vector3(0.46, 0.05, 0.4), 0.02)                                    # hatch and its latches
	for sx in [-0.14, 0.14]: k.box("grey", Vector3(sx, 0.262, 0.17), Vector3(0.05, 0.03, 0.06), 0.01)
	for sx in [-1.0, 1.0]:
		for y in [-0.07, -0.02, 0.03]: k.box("dark", Vector3(sx * 0.45, y, 0), Vector3(0.012, 0.022, 0.26), 0.005)     # side vents
	var fwd := Basis(Vector3.RIGHT, PI / 2)
	k.turn("dark", [[0.12, 0.0], [0.12, 0.03], [0.105, 0.045], [0.085, 0.045], [0.075, 0.03]], Transform3D(fwd, Vector3(0, 0.05, 0.33)), 22)
	# the parcel hangs from a strap on two clamps
	k.box("parcel", Vector3(0, -0.5, 0), Vector3(0.6, 0.5, 0.5), 0.018)
	k.box("white", Vector3(0, -0.5, 0), Vector3(0.075, 0.506, 0.506), 0.019)
	for sx in [-0.19, 0.19]: k.box("dark", Vector3(sx, -0.5, 0), Vector3(0.035, 0.514, 0.514), 0.02)
	k.box("dark", Vector3(0, -0.21, 0), Vector3(0.44, 0.07, 0.16), 0.015)
	for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var hub := Vector3(s.x * 0.6, 0.2, s.y * 0.5)
		k.tube("dark", [Vector3(s.x * 0.36, 0.1, s.y * 0.24), Vector3(s.x * 0.48, 0.12, s.y * 0.37), hub + Vector3(0, -0.05, 0)], 0.036, 8)
		k.turn("grey", [[0.0, -0.09], [0.045, -0.085], [0.07, -0.06], [0.072, 0.02], [0.06, 0.035], [0.0, 0.035]], Transform3D(Basis.IDENTITY, hub), 16)
	_cache.hull = k.meshes()
	k = Shapes500.new()
	k.turn("dark", [[0.05, 0.035], [0.05, 0.065], [0.035, 0.085], [0.0, 0.09]], Transform3D.IDENTITY, 12)
	k.blade("grey", 1.0); k.blade("grey", -1.0)
	_cache.rotor = k.meshes()
	var disc := CylinderMesh.new(); disc.top_radius = 0.31; disc.bottom_radius = 0.31; disc.height = 0.004; disc.radial_segments = 28; disc.rings = 1
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.2, 0.22, 0.26, 0.16); dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dm.roughness = 0.8
	disc.material = dm; _cache.disc = disc

static func _put(J: Node, meshes: Dictionary, to: Node3D) -> void:
	for key in meshes:
		var mi := MeshInstance3D.new(); mi.mesh = meshes[key]; mi.material_override = J.mats[key]; to.add_child(mi)

static func _ball(J: Node, r: float, at: Vector3, to: Node3D) -> void:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 16; s.rings = 8
	var mi := MeshInstance3D.new(); mi.mesh = s; mi.material_override = J.mats.red; mi.position = at; to.add_child(mi)

## Small shapes gathered per material.
class Shapes500:
	# o739: on a launch that keeps shapes on disk the calls below are only written down (as bytes, so what the caller does with
	# its arrays afterwards can't change them) and drawn when the finished meshes are not in the file yet, or when somebody
	# reads or adds to the corners (p, n, ix) himself.
	const Kept := preload("res://scripts/level/load614/load614_mesh.gd")
	var _p := {}; var _n := {}; var _x := {}
	var p: Dictionary:
		get:
			if _rec: _play()
			return _p
	var n: Dictionary:
		get:
			if _rec: _play()
			return _n
	var ix: Dictionary:
		get:
			if _rec: _play()
			return _x
	var _rec: bool = Kept.noting()
	var _said: Array = []      # the calls so far
	var _names := {}           # the materials they draw in

	func _note(m: String, call: Array) -> void: _said.append(var_to_bytes(call)); _names[m] = true

	func _play() -> void:
		_rec = false
		for b: PackedByteArray in _said: _run(bytes_to_var(b))
		_said = []

	func _run(c: Array) -> void:
		match c[0]:
			"box": box(c[1], c[2], c[3], c[4], c[5])
			"turn": turn(c[1], c[2], c[3], c[4])
			"tube": tube(c[1], c[2], c[3], c[4])
			"blade": blade(c[1], c[2])
			"grid": _grid(c[1], c[2], c[3], c[4])

	## has anything been drawn in material `m`?
	func has(m: String) -> bool: return _names.has(m) if _rec else _p.has(m)

	func _grid(m: String, vs: PackedVector3Array, ns: PackedVector3Array, cols: int) -> void:
		if _rec: _note(m, ["grid", m, vs, ns, cols]); return
		if not _p.has(m): _p[m] = PackedVector3Array(); _n[m] = PackedVector3Array(); _x[m] = PackedInt32Array()
		var b: int = _p[m].size()
		_p[m].append_array(vs); _n[m].append_array(ns)
		var q: PackedInt32Array = _x[m]
		for r in vs.size() / cols - 1:
			for c in cols - 1:
				var a := b + r * cols + c
				_tri(q, vs, ns, b, a, a + 1, a + cols + 1); _tri(q, vs, ns, b, a, a + cols + 1, a + cols)
		_x[m] = q

	## wound to face the way its normals point; slivers dropped
	func _tri(q: PackedInt32Array, vs: PackedVector3Array, ns: PackedVector3Array, b: int, i: int, j: int, k: int) -> void:
		var f := (vs[k - b] - vs[i - b]).cross(vs[j - b] - vs[i - b])
		if f.length_squared() < 1e-14: return
		if f.dot(ns[i - b] + ns[j - b] + ns[k - b]) >= 0.0: q.append(i); q.append(j); q.append(k)
		else: q.append(i); q.append(k); q.append(j)

	## a box with rounded edges and flat faces
	func box(m: String, at: Vector3, size: Vector3, r: float, seg := 2) -> void:
		if _rec: _note(m, ["box", m, at, size, r, seg]); return
		var hs := size * 0.5
		r = minf(r, minf(hs.x, minf(hs.y, hs.z)) * 0.98)
		var inner := hs - Vector3.ONE * r
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var u := (ax + 1) % 3; var v := (ax + 2) % 3
				var vs := PackedVector3Array(); var ns := PackedVector3Array()
				var st: Array = []      # along each side: the rounded edge (a quarter turn, half of it on this face), then the flat
				for i in seg + 1: st.append([-1.0, -tan(PI / 4.0 * (1.0 - float(i) / seg))])
				for i in seg + 1: st.append([1.0, tan(PI / 4.0 * float(i) / seg)])
				for a in st:
					for c in st:
						var d := Vector3.ZERO; d[ax] = sg; d[u] = a[1]; d[v] = c[1]; d = d.normalized()
						var q := Vector3.ZERO; q[ax] = sg * inner[ax]; q[u] = a[0] * inner[u]; q[v] = c[0] * inner[v]
						vs.append(at + q + d * r); ns.append(d)
				_grid(m, vs, ns, st.size())

	## a profile of [radius, height] turned about Y; edges sharper than 35 degrees stay crisp
	func turn(m: String, prof: Array, xf: Transform3D, seg := 16) -> void:
		if _rec and prof.size() > 1: _note(m, ["turn", m, prof, xf, seg]); return
		var up := 1.0      # which side is out: a profile walks up the outside, or from the rim in over the top
		for i in prof.size() - 1:
			var a := Vector2(prof[i][0], prof[i][1]); var b := Vector2(prof[i + 1][0], prof[i + 1][1])
			var t := (b - a).normalized()
			var fn := Vector2(t.y, -t.x) * up
			var n0 := fn; var n1 := fn
			if i > 0:
				var tp := (a - Vector2(prof[i - 1][0], prof[i - 1][1])).normalized()
				if tp.dot(t) > 0.82: n0 = (fn + Vector2(tp.y, -tp.x)).normalized()
			if i < prof.size() - 2:
				var tn := (Vector2(prof[i + 2][0], prof[i + 2][1]) - b).normalized()
				if tn.dot(t) > 0.82: n1 = (fn + Vector2(tn.y, -tn.x)).normalized()
			var vs := PackedVector3Array(); var ns := PackedVector3Array()
			for e in [[a, n0], [b, n1]]:
				for s in seg + 1:
					var an := TAU * s / seg
					vs.append(xf * Vector3(cos(an) * e[0].x, e[0].y, sin(an) * e[0].x))
					ns.append((xf.basis * Vector3(cos(an) * e[1].x, e[1].y, sin(an) * e[1].x)).normalized())
			_grid(m, vs, ns, seg + 1)

	func tube(m: String, pts: Array, r: float, seg := 8) -> void:
		if _rec: _note(m, ["tube", m, pts, r, seg]); return
		var c := Curve3D.new(); c.bake_interval = 0.03
		for i in pts.size():
			var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - pts[maxi(i - 1, 0)]) / 6.0
			c.add_point(pts[i], -t, t)
		var bp := c.get_baked_points()
		var side := Vector3.RIGHT if absf((bp[1] - bp[0]).normalized().x) < 0.8 else Vector3.UP
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for i in bp.size():
			var t := (bp[mini(i + 1, bp.size() - 1)] - bp[maxi(i - 1, 0)]).normalized()
			side = (side - t * side.dot(t)).normalized()
			var o := t.cross(side)
			for s in seg + 1:
				var d := side * cos(TAU * s / seg) + o * sin(TAU * s / seg)
				vs.append(bp[i] + d * r); ns.append(d)
		_grid(m, vs, ns, seg + 1)

	## one rotor blade: narrow at the hub, widest past the middle, twisted, rounded tip
	func blade(m: String, s: float) -> void:
		if _rec: _note(m, ["blade", m, s]); return
		for side in [1.0, -1.0]:
			var vs := PackedVector3Array(); var ns := PackedVector3Array()
			for st in [[0.03, 0.022, 0.5], [0.09, 0.032, 0.42], [0.18, 0.042, 0.28], [0.27, 0.038, 0.18], [0.3, 0.026, 0.15], [0.31, 0.008, 0.14]]:
				var ch: Vector3 = Vector3(0, sin(st[2]), cos(st[2]) * s) * st[1]
				var nn: Vector3 = Vector3(0, cos(st[2]), -sin(st[2]) * s) * side
				for w in [-1.0, 0.0, 1.0]:
					vs.append(Vector3(st[0] * s, 0.06, 0) + ch * w + nn * (0.006 if w == 0.0 else 0.001)); ns.append((nn + ch.normalized() * w * 0.4).normalized())
			_grid(m, vs, ns, 3)

	func meshes() -> Dictionary:
		if _rec and not _said.is_empty(): return Kept.meshes("s500", _said, _draw)
		return _draw()

	func _draw() -> Dictionary:
		if _rec: _play()
		var out := {}
		for m in _p:
			var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _p[m]; a[Mesh.ARRAY_NORMAL] = _n[m]; a[Mesh.ARRAY_INDEX] = _x[m]
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out[m] = am
		return out
