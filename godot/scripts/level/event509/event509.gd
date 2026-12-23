extends RefCounted
## event509: the seven street moments of event78 hold up close. PC only; `--no-event509` = off.
## event78 builds each one from bare boxes, ten-sided cylinders and balls. Once one is placed, refit() takes those pieces away
## and puts proper ones in their stead: a planked crate slung under a grooved pulley, a stone basin with a handwheel on its
## standpipe, a flared bell on a braced post, a toy tug with a cabin and fenders, a generator with louvres and skids, lamp
## posts with hoods, a girder hoist with railings, a stitched kite with bows, a planter of folded pinwheels. The hoist's
## worker, a cylinder with a ball for a head, is one of the town's own citizens in a hard hat (existing model and clips).
## The nodes event78 moves, hides, spins or recolours (m.wheel, m.rope, m.pool, m.flame, m.lamps, m.arm, the rotors...) stay
## the same nodes in the same places. Places, targets, triggers, tips and timing are untouched.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const G1057 := preload("res://scripts/level/g1057/g1057.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-event509") and Device.tier() == "pc"
static var _kits := {}
static var _mats := {}

static func _mat(k: String) -> Material:
	if _mats.has(k): return _mats[k]
	var m: Material
	match k:
		"wood": m = M.wood(Color(0.86, 0.66, 0.46))
		"wood_dark": m = M.wood(Color(0.62, 0.47, 0.36))
		"steel": m = M.std(Color(0.5, 0.56, 0.62), 0.6, 0.42)
		"dark": m = M.std(Color(0.2, 0.22, 0.26), 0.45, 0.5)
		"rubber": m = M.std(Color(0.1, 0.105, 0.115), 0.0, 0.85)
		"brass": m = M.std(Color(0.95, 0.72, 0.28), 0.9, 0.3)
		"yellow": m = M.std(Color(0.95, 0.72, 0.2), 0.15, 0.45)
		"orange": m = M.std(Color(0.95, 0.52, 0.15), 0.15, 0.45)
		"red": m = M.std(Color(0.85, 0.22, 0.18), 0.15, 0.42)
		"cream": m = M.std(Color(0.95, 0.91, 0.82), 0.0, 0.6)
		"glass": m = M.std(Color(0.2, 0.34, 0.42), 0.3, 0.12)
		"rust": m = M.std(Color(0.55, 0.36, 0.25), 0.3, 0.8)
		"stone": m = M.std(Color(0.62, 0.66, 0.7), 0.0, 0.85)
		"pipe": m = M.std(Color(0.35, 0.5, 0.6), 0.5, 0.42)
		"rope": m = M.std(Color(0.75, 0.65, 0.45), 0.0, 0.95)
		"soil": m = M.std(Color(0.3, 0.2, 0.14), 0.0, 1.0)
		_: m = M.std(Color(k), 0.0, 0.75)
	m = G1057.worn(k, m)      # g1057: up close, plain colours
	_mats[k] = m
	return m

static func _kit(id: String, make: Callable) -> Dictionary:
	if not _kits.has(id):
		var s := J500.Shapes500.new(); make.call(s); _kits[id] = s.meshes()
	return _kits[id]

static func _put(id: String, to: Node3D, make: Callable, shadow := true) -> void:
	var k := _kit(id, make)
	for key in k:
		var mi := MeshInstance3D.new(); mi.name = "E509_" + key.trim_prefix("#"); mi.mesh = k[key]; mi.material_override = _mat(key)
		if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		to.add_child(mi)

static func _clear(n: Node3D, keep: Array = []) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and not (c in keep): n.remove_child(c); c.free()

static func _bolt(s, at: Vector3, face := Vector3.UP, r := 0.03) -> void:
	var b := Basis(Quaternion(Vector3.UP, face)) if face.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI)
	s.turn("steel", [[r, -0.006], [r, r * 0.45], [r * 0.7, r * 0.75], [0.0, r * 0.75]], Transform3D(b, at), 6)

## a post with a bolted foot
static func _post(s, mat: String, x: float, r: float, h: float) -> void:
	var at := Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))
	s.turn(mat, [[r * 2.1, 0.0], [r * 2.1, 0.04], [r * 1.9, 0.06], [r * 1.3, 0.08], [r * 1.12, 0.2], [r, 0.24], [r * 0.92, h], [r * 1.1, h + 0.01], [r * 1.1, h + 0.05], [0.0, h + 0.09]], at, 20)
	for i in 4: _bolt(s, Vector3(x + cos(TAU * (i + 0.5) / 4.0) * r * 1.65, 0.055, sin(TAU * (i + 0.5) / 4.0) * r * 1.65), Vector3.UP, r * 0.2)

static func _ring(s, mat: String, at: Transform3D, r: float, t: float, seg := 28) -> void:
	var p := []
	for i in 13: p.append([r + cos(TAU * i / 12.0 - PI / 2.0) * t, sin(TAU * i / 12.0 - PI / 2.0) * t])
	s.turn(mat, p, at, seg)

## a sheet seen from both sides: f(u, v) over 0..1
static func _sheet(s, mat: String, f: Callable, nu: int, nv: int) -> void:
	for sd in [1.0, -1.0]:
		var vs := PackedVector3Array(); var ns := PackedVector3Array()
		for i in nu + 1:
			for j in nv + 1:
				var u := float(i) / nu; var v := float(j) / nv
				var du: Vector3 = f.call(minf(u + 0.02, 1.0), v) - f.call(maxf(u - 0.02, 0.0), v)
				var dv: Vector3 = f.call(u, minf(v + 0.02, 1.0)) - f.call(u, maxf(v - 0.02, 0.0))
				var n := du.cross(dv)
				n = (n.normalized() if n.length_squared() > 1e-14 else Vector3.BACK) * sd
				vs.append(f.call(u, v) + n * 0.002); ns.append(n)
		s._grid(mat, vs, ns, nv + 1)

static func refit(m: Dictionary) -> void:
	if not ON: return
	match m.id:
		"fruit": _fruit(m)
		"valve": _valve(m)
		"bell": _bell(m)
		"lamps": _lamps(m)
		"lift": _lift(m)
		"kite": _kite(m)
		"pinwheel": _pinwheel(m)

const Z90 := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))      # Y turned to -X
const X90 := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))      # Y turned to Z

static func _fruit(m: Dictionary) -> void:
	_clear(m.root, [m.wheel])
	_put("derrick", m.root, func(s):
		_post(s, "steel", 0.0, 0.14, 4.8)
		s.box("steel", Vector3(0, 4.72, 0.95), Vector3(0.14, 0.14, 2.1), 0.025)
		s.tube("steel", [Vector3(0, 3.7, 0.08), Vector3(0, 4.2, 0.5), Vector3(0, 4.67, 0.95)], 0.045, 10)
		s.box("dark", Vector3(0, 4.72, 2.0), Vector3(0.18, 0.18, 0.06), 0.02)
		for x in [-0.1, 0.1]:
			s.box("dark", Vector3(x, 4.56, 1.8), Vector3(0.03, 0.42, 0.14), 0.01, 1)
			_bolt(s, Vector3(x * 1.15, 4.45, 1.8), Vector3(signf(x), 0, 0), 0.05)
		s.box("dark", Vector3(0, 1.2, 0.16), Vector3(0.26, 0.34, 0.12), 0.03)      # the cleat the rope is made fast to
		_ring(s, "rope", Transform3D(X90, Vector3(0, 1.2, 0.25)), 0.13, 0.035))
	(m.wheel as MeshInstance3D).mesh = _kit("pulley", func(s):
		s.turn("m", [[0.0, -0.05], [0.06, -0.05], [0.08, -0.03], [0.24, -0.03], [0.27, -0.06], [0.34, -0.06], [0.34, -0.04], [0.285, -0.012], [0.285, 0.012], [0.34, 0.04], [0.34, 0.06], [0.27, 0.06],
			[0.24, 0.03], [0.08, 0.03], [0.06, 0.05], [0.0, 0.05]], Transform3D.IDENTITY, 32)).m
	_clear(m.crate)
	_put("fruitcrate", m.crate, func(s):
		var h := Vector3(0.475, 0.3, 0.475)
		s.box("wood_dark", Vector3(0, -0.03, 0), Vector3(0.88, 0.5, 0.88), 0.02, 1)
		for y in [-0.2, 0.0, 0.2]:
			for sd in [-1.0, 1.0]:
				s.box("wood", Vector3(0, y, sd * h.z), Vector3(1.0, 0.16, 0.035), 0.01, 1)
				s.box("wood", Vector3(sd * h.x, y, 0), Vector3(0.035, 0.16, 1.0), 0.01, 1)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				s.box("wood", Vector3(x * (h.x + 0.01), 0, z * (h.z + 0.01)), Vector3(0.09, 0.64, 0.09), 0.015, 1)
				for y in [-0.2, 0.2]: _bolt(s, Vector3(x * (h.x + 0.01), y, z * (h.z + 0.055)), Vector3(0, 0, z), 0.014)
				s.tube("rope", [Vector3(x * 0.53, -0.32, z * 0.53), Vector3(x * 0.54, 0.0, z * 0.54), Vector3(x * 0.52, 0.32, z * 0.52), Vector3(x * 0.2, 0.75, z * 0.2), Vector3(0, 0.95, 0)], 0.018, 6)
		for a in 2:
			for y in [-0.315, 0.12]:
				for sd in [-1.0, 1.0]:
					var q := [Vector3(-0.54, y, sd * 0.545), Vector3(0, y - 0.02, sd * 0.55), Vector3(0.54, y, sd * 0.545)]
					if a == 1: q = q.map(func(v): return Vector3(v.z, v.y, v.x))
					s.tube("rope", q, 0.014, 6)
		var c := ["#f2593f", "#fac733", "#8ccc4d"]
		var at := [Vector3(-0.27, 0.3, -0.25), Vector3(0.02, 0.31, -0.27), Vector3(0.28, 0.3, -0.22), Vector3(-0.25, 0.31, 0.04), Vector3(0.03, 0.38, 0.02), Vector3(0.28, 0.31, 0.07), Vector3(-0.23, 0.3, 0.29), Vector3(0.05, 0.31, 0.29), Vector3(0.29, 0.28, 0.3)]
		for i in at.size(): _apple(s, c[(i * 2 + i / 3) % 3], at[i], 0.155, i * 0.9))

static func _apple(s, key: String, at: Vector3, r: float, lean: float) -> void:
	var xf := Transform3D(Basis(Vector3(cos(lean), 0, sin(lean)), 0.35), at)
	s.turn(key, [[0.0, -0.8 * r], [0.2 * r, -0.92 * r], [0.55 * r, -0.8 * r], [0.88 * r, -0.4 * r], [r, 0.1 * r], [0.9 * r, 0.55 * r], [0.6 * r, 0.86 * r], [0.25 * r, 0.88 * r], [0.0, 0.7 * r]], xf, 16)
	s.tube("wood_dark", [xf * Vector3(0, 0.7 * r, 0), xf * Vector3(0.02, 1.0 * r, 0), xf * Vector3(0.05, 1.25 * r, 0)], 0.011, 5)

## one loose fruit, for the burst (event78 colours it)
static func fruit_mesh() -> Mesh: return _kit("oneapple", func(s): _apple2(s)).m
static func _apple2(s) -> void:
	var r := 0.17
	s.turn("m", [[0.0, -0.8 * r], [0.2 * r, -0.92 * r], [0.55 * r, -0.8 * r], [0.88 * r, -0.4 * r], [r, 0.1 * r], [0.9 * r, 0.55 * r], [0.6 * r, 0.86 * r], [0.25 * r, 0.88 * r], [0.0, 0.7 * r]], Transform3D.IDENTITY, 16)

static func _valve(m: Dictionary) -> void:
	_clear(m.root, [m.pool])
	_put("basin", m.root, func(s):
		s.turn("stone", [[1.25, 0.0], [1.25, 0.05], [1.2, 0.08], [1.17, 0.12], [1.17, 0.27], [1.2, 0.31], [1.25, 0.34], [1.25, 0.42], [1.21, 0.46], [1.05, 0.46], [1.01, 0.43], [0.99, 0.37], [0.0, 0.37]], Transform3D.IDENTITY, 48)
		for i in 12:      # the joints between its stones
			var a := TAU * i / 12.0
			s.tube("dark", [Vector3(cos(a) * 1.172, 0.12, sin(a) * 1.172), Vector3(cos(a) * 1.172, 0.27, sin(a) * 1.172)], 0.007, 4)
		s.turn("dark", [[0.16, 0.372], [0.15, 0.385], [0.0, 0.385]], Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0.3)), 16)      # the drain
		s.turn("pipe", [[0.3, 0.37], [0.3, 0.42], [0.27, 0.44], [0.17, 0.45], [0.16, 0.5], [0.16, 0.92], [0.2, 0.93], [0.2, 1.27], [0.16, 1.28], [0.16, 1.6], [0.23, 1.61], [0.23, 1.68], [0.16, 1.7], [0.13, 1.8], [0.17, 1.92], [0.15, 1.98],
			[0.09, 1.98], [0.08, 1.9], [0.0, 1.9]], Transform3D.IDENTITY, 24)
		for i in 6: _bolt(s, Vector3(cos(TAU * i / 6.0) * 0.235, 0.435, sin(TAU * i / 6.0) * 0.235), Vector3.UP, 0.02)
		s.turn("pipe", [[0.09, 0.1], [0.09, 0.16], [0.06, 0.18], [0.03, 0.19], [0.03, 0.22], [0.0, 0.22]], Transform3D(X90, Vector3(0, 1.1, 0)), 16))
	_clear(m.wheel)
	_put("handwheel", m.wheel, func(s):
		_ring(s, "red", Transform3D(X90, Vector3.ZERO), 0.3, 0.032)
		for i in 5:
			var d := Vector3(cos(TAU * i / 5.0), sin(TAU * i / 5.0), 0)
			s.tube("red", [d * 0.05, d * 0.17 + Vector3(0, 0, 0.015), d * 0.29], 0.02, 8)
		s.turn("red", [[0.07, -0.03], [0.07, 0.03], [0.05, 0.045], [0.0, 0.045]], Transform3D(X90, Vector3.ZERO), 16)
		_bolt(s, Vector3(0, 0, 0.045), Vector3(0, 0, 1), 0.03))

static func _bell(m: Dictionary) -> void:
	_clear(m.root)
	_put("bellpost", m.root, func(s):
		_post(s, "wood_dark", 0.0, 0.12, 2.8)
		s.box("wood_dark", Vector3(0, 2.75, 0.52), Vector3(0.12, 0.12, 1.16), 0.02)
		s.tube("dark", [Vector3(0, 2.1, 0.1), Vector3(0, 2.42, 0.28), Vector3(0, 2.69, 0.62)], 0.03, 8)
		for x in [-0.075, 0.075]: s.box("dark", Vector3(x, 2.7, 1.0), Vector3(0.02, 0.2, 0.1), 0.006, 1)
		s.tube("dark", [Vector3(-0.09, 2.7, 1.0), Vector3(0.09, 2.7, 1.0)], 0.018, 8))
	_clear(m.swing)
	_put("bell", m.swing, func(s):
		s.turn("brass", [[0.36, -0.74], [0.4, -0.76], [0.43, -0.75], [0.42, -0.71], [0.35, -0.62], [0.31, -0.5], [0.285, -0.36], [0.26, -0.25], [0.2, -0.18], [0.1, -0.145], [0.0, -0.14]], Transform3D.IDENTITY, 32)
		if preload("res://scripts/level/g932/g932.gd").ON: s.turn("brass", [[0.0, -0.18], [0.18, -0.21], [0.235, -0.28], [0.27, -0.45], [0.3, -0.6], [0.36, -0.74]], Transform3D.IDENTITY, 32)      # its inside (g932: it faced out, so the sky showed through)
		else: s.turn("brass", [[0.0, -0.18], [0.18, -0.21], [0.235, -0.28], [0.27, -0.45], [0.3, -0.6], [0.36, -0.74]].map(func(p): return [p[0], -p[1]]), Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 32)      # its inside
		for y in [-0.64, -0.3]: _ring(s, "brass", Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), 0.36 if y < -0.5 else 0.272, 0.012)
		s.turn("dark", [[0.05, -0.16], [0.05, -0.08], [0.03, -0.04], [0.03, 0.02], [0.0, 0.02]], Transform3D.IDENTITY, 12)
		s.tube("dark", [Vector3(0, -0.2, 0), Vector3(0, -0.5, 0), Vector3(0, -0.76, 0)], 0.016, 8)
		s.turn("dark", [[0.0, -0.89], [0.06, -0.87], [0.085, -0.81], [0.06, -0.75], [0.0, -0.73]], Transform3D.IDENTITY, 16))
	_clear(m.tug, [m.flame])
	(m.flame as MeshInstance3D).mesh = _kit("flame", func(s): s.turn("m", [[0.42, -0.45], [0.45, -0.38], [0.36, -0.05], [0.22, 0.25], [0.08, 0.43], [0.0, 0.45]], Transform3D.IDENTITY, 20)).m
	_put("tug", m.tug, func(s):
		s.box("red", Vector3(0.05, -0.05, 0), Vector3(2.8, 0.8, 1.3), 0.34, 4)
		s.box("cream", Vector3(0, 0.3, 0), Vector3(3.06, 0.14, 1.4), 0.06)
		s.box("wood", Vector3(0, 0.365, 0), Vector3(2.86, 0.04, 1.22), 0.015, 1)
		for i in 9: s.box("wood_dark", Vector3(-1.2 + i * 0.3, 0.387, 0), Vector3(0.012, 0.006, 1.2), 0.002, 1)
		s.box("cream", Vector3(-0.3, 0.82, 0), Vector3(1.0, 0.88, 0.95), 0.07)
		s.box("red", Vector3(-0.3, 1.27, 0), Vector3(1.14, 0.08, 1.08), 0.03)
		for sd in [-1.0, 1.0]:
			for x in [-0.55, -0.05]: _ring(s, "brass", Transform3D(X90, Vector3(x, 0.9, sd * 0.477)), 0.13, 0.02, 18)
			for x in [-0.55, -0.05]: s.turn("glass", [[0.13, -0.01], [0.13, 0.008], [0.0, 0.012]], Transform3D(X90 if sd > 0.0 else Basis(Vector3.RIGHT, -PI / 2), Vector3(x, 0.9, sd * 0.477)), 18)
			for x in [-1.0, -0.3, 0.45, 1.1]: _ring(s, "rubber", Transform3D(X90, Vector3(x, -0.02, sd * 0.69)), 0.15, 0.055, 18)      # tyre fenders
			for x in [0.55, 0.95, 1.32]: s.tube("dark", [Vector3(x, 0.36, sd * 0.6), Vector3(x, 0.66, sd * 0.6)], 0.018, 6)
			s.tube("dark", [Vector3(0.24, 0.66, sd * 0.6), Vector3(0.9, 0.66, sd * 0.6), Vector3(1.32, 0.66, sd * 0.6)], 0.018, 6)
		s.box("glass", Vector3(0.203, 0.92, 0), Vector3(0.02, 0.3, 0.7), 0.008, 1)
		_ring(s, "rubber", Transform3D(Z90, Vector3(1.47, 0.0, 0)), 0.2, 0.08, 20)
		s.turn("dark", [[0.2, 1.3], [0.24, 1.31], [0.24, 1.36], [0.19, 1.38], [0.18, 1.78], [0.23, 1.96], [0.2, 1.97], [0.16, 1.85], [0.0, 1.85]], Transform3D(Basis.IDENTITY, Vector3(-0.3, 0, 0)), 20)
		s.turn("brass", [[0.187, 1.5], [0.205, 1.51], [0.205, 1.62], [0.187, 1.63]], Transform3D(Basis.IDENTITY, Vector3(-0.3, 0, 0)), 20)
		s.turn("dark", [[0.36, -0.62], [0.47, -0.62], [0.5, -0.58], [0.5, -0.46], [0.4, -0.38], [0.0, -0.36]], Transform3D(Basis.IDENTITY, Vector3(0.2, 0, 0)), 24))

static func _lamps(m: Dictionary) -> void:
	_clear(m.gen)
	_put("generator", m.gen, func(s):
		s.box("orange", Vector3(0, 0.44, 0), Vector3(0.88, 0.7, 0.68), 0.07, 3)
		for sd in [-1.0, 1.0]:
			s.box("dark", Vector3(-0.1, 0.52, sd * 0.342), Vector3(0.5, 0.3, 0.02), 0.01, 1)
			for i in 5: s.box("steel", Vector3(-0.1, 0.42 + i * 0.05, sd * 0.354), Vector3(0.46, 0.014, 0.018), 0.005, 1)
			s.tube("dark", [Vector3(-0.52, 0.12, sd * 0.3), Vector3(-0.42, 0.04, sd * 0.3), Vector3(0.42, 0.04, sd * 0.3), Vector3(0.52, 0.12, sd * 0.3)], 0.032, 8)
			for x in [-0.36, 0.36]: _bolt(s, Vector3(x, 0.24, sd * 0.342), Vector3(0, 0, sd), 0.024)
		s.tube("dark", [Vector3(-0.3, 0.76, 0), Vector3(-0.28, 0.92, 0), Vector3(0.02, 0.92, 0), Vector3(0.04, 0.76, 0)], 0.022, 8)
		s.turn("steel", [[0.13, 0.78], [0.13, 0.81], [0.09, 0.83], [0.085, 1.12], [0.1, 1.13], [0.1, 1.17], [0.07, 1.18], [0.06, 1.1], [0.0, 1.1]], Transform3D(Basis.IDENTITY, Vector3(0.25, 0, 0)), 16)
		s.turn("steel", [[0.12, 0.0], [0.12, 0.025], [0.09, 0.035], [0.0, 0.035]], Transform3D(Z90, Vector3(-0.44, 0.5, 0)), 18)      # the pull starter
		s.tube("rubber", [Vector3(-0.475, 0.5, -0.06), Vector3(-0.5, 0.5, 0.0), Vector3(-0.475, 0.5, 0.06)], 0.016, 6))
	var ball: Mesh = _kit("bulb", func(s): s.turn("m", [[0.0, -0.26], [0.08, -0.247], [0.16, -0.205], [0.22, -0.138], [0.254, -0.055], [0.26, 0.0], [0.254, 0.055], [0.22, 0.138], [0.16, 0.205], [0.08, 0.247], [0.0, 0.26]], Transform3D.IDENTITY, 28)).m
	for h in m.lamps:
		var lp: Node3D = (h as Node3D).get_parent()
		_clear(lp, [h]); (h as MeshInstance3D).mesh = ball
		_put("lamppost", lp, func(s):
			_post(s, "dark", 0.0, 0.07, 2.74)
			s.turn("dark", [[0.05, 2.78], [0.14, 2.82], [0.17, 2.88], [0.15, 2.9], [0.0, 2.9]], Transform3D.IDENTITY, 20)
			s.turn("dark", [[0.2, 3.27], [0.3, 3.25], [0.31, 3.27], [0.2, 3.37], [0.06, 3.42], [0.04, 3.47], [0.05, 3.51], [0.0, 3.54]], Transform3D.IDENTITY, 24)
			for i in 3:
				var d := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
				s.tube("dark", [d * 0.14 + Vector3(0, 2.86, 0), d * 0.285 + Vector3(0, 3.05, 0), d * 0.275 + Vector3(0, 3.27, 0)], 0.011, 6))

static func _lift(m: Dictionary) -> void:
	_clear(m.root)
	_put("hoist", m.root, func(s):
		for sd in [-1.0, 1.0]:
			var x: float = sd * 1.2
			s.box("rust", Vector3(x, 2.8, 0), Vector3(0.05, 5.6, 0.2), 0.008, 1)      # girders: a web and two flanges
			for z in [-0.1, 0.1]: s.box("rust", Vector3(x, 2.8, z), Vector3(0.22, 5.6, 0.03), 0.008, 1)
			s.box("dark", Vector3(x, 0.03, 0), Vector3(0.44, 0.06, 0.44), 0.012, 1)
			for bx in [-0.16, 0.16]:
				for z in [-0.16, 0.16]: _bolt(s, Vector3(x + bx, 0.06, z), Vector3.UP, 0.028)
			s.box("steel", Vector3(x * 0.85, 2.8, 0), Vector3(0.06, 5.3, 0.06), 0.012, 1)
			for i in 4: s.box("dark", Vector3(x * 0.92, 0.7 + i * 1.4, 0), Vector3(0.16, 0.05, 0.05), 0.01, 1)
			s.tube("rust", [Vector3(x, 4.9, 0), Vector3(x - sd * 0.32, 5.25, 0), Vector3(x - sd * 0.6, 5.5, 0)], 0.04, 8)
		s.box("rust", Vector3(0, 5.6, 0), Vector3(2.9, 0.22, 0.06), 0.01, 1)
		for y in [5.5, 5.7]: s.box("rust", Vector3(0, y, 0), Vector3(2.9, 0.03, 0.3), 0.008, 1)
		for x in [-0.09, 0.09]: s.box("dark", Vector3(x, 5.36, 0), Vector3(0.025, 0.34, 0.12), 0.008, 1)
		s.turn("yellow", [[0.0, -0.05], [0.2, -0.05], [0.2, -0.03], [0.15, -0.01], [0.15, 0.01], [0.2, 0.03], [0.2, 0.05], [0.0, 0.05]], Transform3D(Z90, Vector3(0, 5.3, 0)), 24))
	_clear(m.car)
	_put("hoistcar", m.car, func(s):
		s.box("yellow", Vector3(0, 0, 0.3), Vector3(2.0, 0.16, 1.7), 0.025)
		s.box("dark", Vector3(0, 0.083, 0.3), Vector3(1.86, 0.012, 1.56), 0.004, 1)
		for i in 7: s.box("steel", Vector3(-0.78 + i * 0.26, 0.092, 0.3), Vector3(0.03, 0.012, 1.5), 0.004, 1)
		for p in [Vector3(-0.97, 0, 1.1), Vector3(0.97, 0, 1.1), Vector3(-0.97, 0, -0.5), Vector3(0.97, 0, -0.5), Vector3(0, 0, 1.1), Vector3(-0.97, 0, 0.3), Vector3(0.97, 0, 0.3)]:
			s.tube("steel", [p + Vector3(0, 0.06, 0), p + Vector3(0, 0.55, 0)], 0.026, 8)
		for y in [0.32, 0.55]:
			s.tube("steel", [Vector3(-0.97, y, 1.1), Vector3(0, y, 1.1), Vector3(0.97, y, 1.1)], 0.026, 8)
			for sd in [-1.0, 1.0]: s.tube("steel", [Vector3(sd * 0.97, y, -0.5), Vector3(sd * 0.97, y, 0.3), Vector3(sd * 0.97, y, 1.1)], 0.026, 8)
		s.box("yellow", Vector3(0, 0.15, 1.1), Vector3(1.94, 0.12, 0.025), 0.008, 1)
		for sd in [-1.0, 1.0]:
			s.box("yellow", Vector3(sd * 0.97, 0.15, 0.3), Vector3(0.025, 0.12, 1.6), 0.008, 1)
			for y in [-0.14, 0.16]: s.box("dark", Vector3(sd * 1.0, y, 0.0), Vector3(0.1, 0.12, 0.16), 0.02))      # shoes on the guide rails
	_worker(m)

## one of the town's citizens in a hard hat, waving with his own clip (m.arm still turns, with nothing on it)
static func _worker(m: Dictionary) -> void:
	var path: String = Model54.path("res://models/citizens/cit_mole.glb")
	if not ResourceLoader.exists(path): return
	var who: Node3D = (load(path) as PackedScene).instantiate()
	var ap: AnimationPlayer = who.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = who.find_child("Skeleton3D", true, false)
	if ap == null or sk == null or not ap.has_animation("wave"): who.free(); return
	_clear(m.worker); _clear(m.arm)
	(m.worker as Node3D).add_child(who)
	ap.get_animation("wave").loop_mode = Animation.LOOP_LINEAR
	ap.active = false
	(m.worker as Node3D).visibility_changed.connect(func():      # he stands still and costs nothing until the hoist is freed
		if is_instance_valid(ap): ap.active = (m.worker as Node3D).visible; ap.play("wave"))
	var hi := -1
	for i in sk.get_bone_count(): if sk.get_bone_name(i).to_lower() == "head": hi = i
	if hi < 0: return
	var at := BoneAttachment3D.new(); at.bone_name = sk.get_bone_name(hi); sk.add_child(at)
	var hat := Node3D.new(); at.add_child(hat)
	# upright over the head in the rest pose, whatever way the bone itself points and however the rig is scaled
	var rest: Transform3D = sk.get_bone_global_rest(hi)
	var sc := 1.0
	var n: Node = sk
	while n != who and n is Node3D: sc *= (n as Node3D).scale.x; n = n.get_parent()
	m.hat = hat
	hat.transform = rest.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE / sc), rest.origin + Vector3(0, HAT_UP / sc, 0))
	_put("hardhat", hat, func(s):
		s.turn("yellow", [[0.21, -0.01], [0.215, 0.0], [0.21, 0.012], [0.165, 0.02], [0.16, 0.06], [0.14, 0.12], [0.09, 0.16], [0.0, 0.172]], Transform3D.IDENTITY, 24)
		s.box("yellow", Vector3(0, 0.0, 0.19), Vector3(0.24, 0.016, 0.14), 0.007, 1)
		s.tube("yellow", [Vector3(0, 0.07, 0.155), Vector3(0, 0.165, 0.06), Vector3(0, 0.178, 0), Vector3(0, 0.165, -0.06), Vector3(0, 0.07, -0.155)], 0.02, 8))
const HAT_UP := 0.26

static func _kite(m: Dictionary) -> void:
	_clear(m.root)
	_put("kitepost", m.root, func(s):
		_post(s, "dark", 0.0, 0.08, 3.4)
		s.tube("dark", [Vector3(0, 3.35, 0), Vector3(0, 3.37, 0.4), Vector3(0, 3.33, 0.76)], 0.04, 10)
		s.tube("dark", [Vector3(0, 2.95, 0.05), Vector3(0, 3.12, 0.28), Vector3(0, 3.34, 0.42)], 0.02, 6))
	var k: Node3D = null
	for c in (m.kite as Node3D).get_children(): if c != m.tail: k = c
	if k != null: (m.kite as Node3D).remove_child(k); k.free()
	_put("kite", m.kite, func(s):
		# a diamond of four panels, bellied out between its two spars
		var tip := [Vector3(0, 0.56, 0), Vector3(0.56, 0.1, 0), Vector3(0, -0.6, 0), Vector3(-0.56, 0.1, 0)]
		var mid := Vector3(0, 0.1, 0)
		for i in 4:
			var a: Vector3 = tip[i]; var b: Vector3 = tip[(i + 1) % 4]
			_sheet(s, "#f24d66" if i % 2 == 0 else "#f9c638", func(u: float, v: float) -> Vector3: return mid.lerp(a.lerp(b, v), u) + Vector3(0, 0, -0.09 * sin(PI * v) * sin(PI * minf(u, 0.85))), 6, 8)
			s.tube("cream", [a, a.lerp(b, 0.5), b], 0.008, 5)
		s.tube("wood", [tip[0], mid + Vector3(0, 0, 0.03), tip[2]], 0.012, 6)
		s.tube("wood", [tip[1], mid + Vector3(0, 0, 0.035), tip[3]], 0.012, 6), false)
	_clear(m.tail)
	_put("kitetail", m.tail, func(s):
		var pts := [Vector3(0, 0, 0)]
		for i in 5: pts.append(Vector3(sin(i * 1.3) * 0.12, -0.2 - i * 0.28, 0))
		s.tube("cream", pts, 0.008, 5)
		for i in 5:
			var p: Vector3 = pts[i + 1]
			for sd in [-1.0, 1.0]:      # a bow
				_sheet(s, "#fac733" if i % 2 == 0 else "#4db3f2", func(u: float, v: float) -> Vector3: return p + Vector3(sd * u * 0.12, (v - 0.5) * (0.02 + 0.11 * u), 0.02 * sin(PI * u) + 0.015 * sin(TAU * v)), 4, 4)
			s.turn("cream", [[0.0, -0.018], [0.018, 0.0], [0.0, 0.018]], Transform3D(Basis.IDENTITY, p), 8), false)

static func _pinwheel(m: Dictionary) -> void:
	_clear(m.root)
	_put("planter", m.root, func(s):
		for y in [0.09, 0.26]:
			for sd in [-1.0, 1.0]:
				s.box("wood_dark", Vector3(0, y, sd * 0.38), Vector3(2.56, 0.155, 0.045), 0.012, 1)
				s.box("wood_dark", Vector3(sd * 1.28, y, 0), Vector3(0.045, 0.155, 0.76), 0.012, 1)
		for x in [-1.27, 0.0, 1.27]:
			for sd in [-1.0, 1.0]: s.box("wood_dark", Vector3(x, 0.185, sd * 0.4), Vector3(0.08, 0.37, 0.05), 0.012, 1)
		s.box("soil", Vector3(0, 0.27, 0), Vector3(2.5, 0.2, 0.74), 0.06, 3)
		for i in 5:
			var x := -1.0 + i * 0.5; var h := 1.0 + (i % 2) * 0.25
			s.turn("cream", [[0.022, 0.36], [0.018, 0.4 + h], [0.012, 0.42 + h], [0.0, 0.42 + h]], Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), 8)
			s.turn("soil", [[0.11, 0.35], [0.07, 0.39], [0.0, 0.4]], Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), 12))
	var cols := ["#f25959", "#facc40", "#59bff2", "#80d966", "#e680d9"]
	var i := 0
	for r in m.rotors:
		_clear(r.n)
		_put("vanes%d" % i, r.n, func(s):
			for b in 4:
				var t := b * PI / 2.0 + 0.4
				var out := Vector3(cos(t), sin(t), 0); var side := Vector3(-sin(t), cos(t), 0)
				# a square's corner folded back to the pin: flat along one edge, curling up and over along the other
				_sheet(s, cols[(i + b) % 5] if b % 2 == 0 else "#ffffff", func(u: float, v: float) -> Vector3:
					var w := v * PI * 0.8
					return (out * (0.26 * u) + side * (0.13 * u * sin(w)) + Vector3(0, 0, 0.012 + 0.075 * u * (1.0 - cos(w)) * 0.6)) * 1.0 - out * (0.1 * u * v), 5, 8)
			s.turn("brass", [[0.03, 0.0], [0.03, 0.1], [0.02, 0.115], [0.0, 0.12]], Transform3D(X90, Vector3.ZERO), 12), false)
		i += 1
