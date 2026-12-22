extends RefCounted
## piece506: the big story moments' machinery holds up close (systems/setpieces.gd). PC only; `--no-piece506` = off.
##  DRUM  the runaway drum: wound cable, planked flanges with a steel tyre and bolts, bevelled spokes, a collar round each hub
##  TOW   the barge's winch (wound drum, cheeks, motor), a chain of real links to each claw (it was a smooth rod), claws with
##        curved, hinged prongs and a domed lamp
## Looks only: sizes, timing, hits, colours, the red lamps and the hazard stripes are untouched; the pieces setpieces.gd moves
## (the drum's spin, the winch, each claw's lamp) stay the same nodes.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const O625 := preload("res://scripts/level/o625/o625.gd")
const LINK := 0.21        # m between links
static var ON: bool = not OS.get_cmdline_user_args().has("--no-piece506") and Device.tier() == "pc"
static var _kits := {}
static var _steel: StandardMaterial3D

static func _mat(sp, key: String) -> Material:
	if key != "steel": return sp._mat(key)
	if _steel == null: _steel = M.std(Color(0.5, 0.53, 0.57), 0.75, 0.38)
	return _steel

static func _kit(id: String, make: Callable) -> Dictionary:
	if not _kits.has(id):
		if O625.ON and O625.note(id, make): return {m = null}      # o625: made ahead, on a worker
		var s := J500.Shapes500.new(); make.call(s); _kits[id] = s.meshes()
	return _kits[id]

static func _put(sp, id: String, to: Node3D, make: Callable, xf := Transform3D.IDENTITY) -> void:
	var k := _kit(id, make)
	for key in k: sp._mi(k[key], _mat(sp, key), Vector3.ZERO, to).transform = xf

static func _bolt(s, at: Vector3, face: Vector3, r: float) -> void:
	var b := Basis(Quaternion(Vector3.UP, face)) if face.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI)
	s.turn("steel", [[r, -0.01], [r, r * 0.45], [r * 0.7, r * 0.75], [0.0, r * 0.75]], Transform3D(b, at), 6)

## rope wound on a drum of radius r over a length `len` (axis Y), strands `d` thick
static func _wound(r: float, length: float, d: float) -> Array:
	var p := [[0.0, -length * 0.5], [r - d * 0.24, -length * 0.5]]
	var n := int(length / d)
	for i in n:
		for q in [0.04, 0.2, 0.4, 0.6, 0.8, 0.96]: p.append([r - d * 0.24 + d * 0.24 * sin(PI * q), -length * 0.5 + (i + q) * length / n])
	p.append([r - d * 0.24, length * 0.5]); p.append([0.0, length * 0.5])
	return p

## the runaway drum (axis Z, radius r, width w) on its `spin` node
static func drum(sp, spin: Node3D, r: float, w: float) -> void:
	var z := Basis(Vector3.RIGHT, PI / 2)
	_put(sp, "drum", spin, func(s):
		s.turn("cable", _wound(r * 0.79, w - 0.62, 0.15), Transform3D(z, Vector3.ZERO), 40)
		for k in 5:      # the bands that hold the winding
			s.turn("dark", [[r * 0.79, -0.05], [r * 0.812, -0.04], [r * 0.812, 0.04], [r * 0.79, 0.05]], Transform3D(z, Vector3(0, 0, -w * 0.36 + k * w * 0.18)), 40)
		s.box("hazard", Vector3.ZERO, Vector3(0.5, r * 1.64, w - 0.8), 0.03)
		for sd in [-1.0, 1.0]:
			var at := Vector3(0, 0, sd * (w * 0.5 - 0.15))
			s.turn("wood", [[0.0, -0.14], [r * 0.95, -0.14], [r * 0.95, 0.14], [0.0, 0.14]], Transform3D(z, at), 40)
			s.turn("dark", [[r * 0.94, -0.15], [r - 0.02, -0.15], [r, -0.13], [r, 0.13], [r - 0.02, 0.15], [r * 0.94, 0.15], [r * 0.94, -0.15]], Transform3D(z, at), 40)
			for f in [-1.0, 1.0]:      # plank seams, both faces
				for k in range(-4, 5):
					var x := k * r * 0.2; var h := sqrt(maxf(0.0, pow(r * 0.94, 2) - x * x))
					s.box("dark", at + Vector3(x, 0, f * 0.141), Vector3(0.022, h * 2.0, 0.006), 0.002, 1)
			for k in 3:
				var b := Basis(Vector3.BACK, k * PI / 3.0)
				var g := J500.Shapes500.new(); g.box("m", Vector3.ZERO, Vector3(0.28, r * 1.88, 0.08), 0.02)
				_add(s, "paint", g, Transform3D(b, Vector3(0, 0, sd * (w * 0.5 + 0.02 + k * 0.002))))
				for e in [-0.86, -0.5, 0.5, 0.86]: _bolt(s, b * Vector3(0, r * e, 0) + Vector3(0, 0, sd * (w * 0.5 + 0.062)), Vector3(0, 0, sd), 0.055)
			for k in 12: _bolt(s, Vector3(cos(TAU * (k + 0.5) / 12.0), sin(TAU * (k + 0.5) / 12.0), 0) * r * 0.895 + Vector3(0, 0, sd * (w * 0.5 - 0.01)), Vector3(0, 0, sd), 0.045)
			var hb := Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, 0, sd))), Vector3(0, 0, sd * (w * 0.5 + 0.1)))
			s.turn("dark", [[0.68, -0.1], [0.66, 0.0], [0.62, 0.03], [0.46, 0.03], [0.45, -0.02]], hb, 32)
			s.turn("red_glow", [[0.45, -0.1], [0.45, 0.14], [0.42, 0.18], [0.36, 0.2], [0.0, 0.2]], hb, 28))

static func _add(s, key: String, g, xf: Transform3D) -> void:
	if not s.p.has(key): s.p[key] = PackedVector3Array(); s.n[key] = PackedVector3Array(); s.ix[key] = PackedInt32Array()
	var b: int = s.p[key].size()
	for i in g.p.m.size(): s.p[key].append(xf * g.p.m[i]); s.n[key].append((xf.basis * g.n.m[i]).normalized())
	for i in g.ix.m: s.ix[key].append(b + i)

## the winch on the barge's rail (its drum's axis is Z); `inboard` = +1 or -1, the way along Z to the hull it stands on
static func winch(sp, w: Node3D, inboard: float) -> void:
	_put(sp, "mount", w, func(s):      # the legs down to the hull: it hung in the air above it
		for sx in [-1.0, 1.0]:
			for z in [-0.7, 0.9]:
				s.tube("dark", [Vector3(sx * 0.42, -0.5, z), Vector3(sx * 0.62, -1.4, z + 0.7), Vector3(sx * 0.8, -2.8, z * 0.5 + 2.2)], 0.13, 10)
			s.tube("dark", [Vector3(sx * 0.62, -1.4, 0.0), Vector3(sx * 0.62, -1.4, 1.6)], 0.07, 8), Transform3D(Basis.IDENTITY if inboard > 0.0 else Basis(Vector3.UP, PI), Vector3.ZERO))
	_put(sp, "winch", w, func(s):
		s.turn("chain", _wound(0.74, 2.1, 0.13), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), 28)
		for sz in [-1.0, 1.0]:
			var xf := Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, 0, sz))), Vector3(0, 0, sz * 1.13))
			s.turn("dark", [[0.0, -0.07], [0.77, -0.07], [0.8, -0.05], [0.8, 0.05], [0.77, 0.07], [0.3, 0.07], [0.28, 0.2], [0.0, 0.2]], xf, 32)
			for k in 8: _bolt(s, Vector3(cos(TAU * k / 8.0) * 0.6, sin(TAU * k / 8.0) * 0.6, sz * 1.2), Vector3(0, 0, sz), 0.05)
			s.box("dark", Vector3(0, 0.32, sz * 1.34), Vector3(0.36, 1.1, 0.12), 0.03)      # the cheeks that carry the boom
		s.box("hazard", Vector3(0, 0.9, 0), Vector3(0.5, 0.5, 4.0), 0.05)
		for sz in [-1.0, 1.0]: s.box("dark", Vector3(0, 0.9, sz * 1.96), Vector3(0.58, 0.58, 0.12), 0.03)
		s.turn("dark", [[0.36, 1.14], [0.36, 1.2], [0.31, 1.24], [0.25, 1.24]], Transform3D.IDENTITY, 20)
		s.turn("red_glow", [[0.25, 1.2], [0.25, 1.46], [0.21, 1.56], [0.12, 1.6], [0.0, 1.6]], Transform3D.IDENTITY, 20))

## a claw (s = 1) or the winch's lock (1.5); returns its lamp, which setpieces.gd pulses about its own middle
static func claw(sp, to: Node3D, k: float) -> MeshInstance3D:
	_put(sp, "claw", to, func(s):
		s.box("hazard", Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.7), 0.05)
		s.box("dark", Vector3(0, 0.25, -0.02), Vector3(0.3, 0.54, 0.74), 0.03)
		s.turn("dark", [[0.22, 0.49], [0.22, 0.52], [0.18, 0.54], [0.0, 0.54]], Transform3D.IDENTITY, 18)
		for sx in [-1.0, 1.0]:
			for sz in [-0.24, 0.24]: _bolt(s, Vector3(sx * 0.452, 0.36, sz), Vector3(sx, 0, 0), 0.035)
			var x: float = sx * 0.3
			# the prong: from its hinge out and round, down past the edge it bites
			s.tube("dark", [Vector3(x, 0.24, 0.32), Vector3(x, 0.2, 0.47), Vector3(x, -0.02, 0.5), Vector3(x, -0.24, 0.4), Vector3(x, -0.4, 0.2)], 0.07, 10)
			s.turn("steel", [[0.07, -0.02], [0.045, 0.09], [0.0, 0.17]], Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, -0.6, -0.8).normalized())), Vector3(x, -0.4, 0.2)), 10)
			s.turn("steel", [[0.0, -0.13], [0.08, -0.13], [0.09, -0.11], [0.09, 0.11], [0.08, 0.13], [0.0, 0.13]], Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0.24, 0.36)), 14), Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
	var dome: Mesh = _kit("clawlamp", func(s): s.turn("m", [[0.0, -0.11], [0.16, -0.11], [0.16, 0.02], [0.13, 0.08], [0.07, 0.11], [0.0, 0.11]], Transform3D.IDENTITY, 18)).m
	var l: MeshInstance3D = sp._mi(dome, sp._mat("red_glow"), Vector3(0, 0.62 * k, 0), to)
	(l as Node3D).scale = Vector3.ONE * k
	return l

## a chain between two points: links laid out from its middle, as many as it needs
static func chain(sp) -> Node3D:
	var link: Mesh = _kit("link", func(s):
		var pts := []
		for i in 13: pts.append(Vector3(sin(TAU * i / 12.0) * 0.075, cos(TAU * i / 12.0) * 0.105 + signf(snappedf(cos(TAU * i / 12.0), 0.01)) * 0.03, 0))
		s.tube("m", pts, 0.03, 6)).m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = link; mm.instance_count = 241
	for i in mm.instance_count:
		var j := (i + 1) / 2 * (1 if i % 2 == 1 else -1)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (PI / 2 if absi(j) % 2 == 1 else 0.0) + PI / 4), Vector3(0, j * LINK, 0)))
	var mi := MultiMeshInstance3D.new(); mi.name = "TowChain"; mi.multimesh = mm; mi.material_override = sp._mat("chain")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.level.add_child(mi)
	return mi

static func hang(mi: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01: return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	(mi as MultiMeshInstance3D).multimesh.visible_instance_count = clampi(int(l / LINK / 2.0) * 2 + 1, 1, 241)
