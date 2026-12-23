extends RefCounted
## plot532: the Roof Gardens' hard pieces hold up close. PC only; `--no-plot532` = off.
## garden_kit.gd's lamp posts were eight-sided poles with a square arm and a bare glowing block, its hives plain six-sided
## drums, its flower beds four slabs, its pots ten-sided cones, its watering can, rake, sacks and barrow boxes and balls.
## Same places, sizes, colours, lights and colliders; garden_kit still builds its own nodes (later passes look for them) and
## this swaps their meshes or hides them. Nothing here draws from garden_kit's random numbers.
const Device := preload("res://scripts/device.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const M := preload("res://scripts/mats.gd")
const I1067 := preload("res://scripts/level/i1067/i1067.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-plot532") and Device.tier() == "pc"
static var _cache := {}
## boards are drawn lying down: the gardens' wood shader runs its grain up each mesh's own Y
static var LIE := {0: Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3.ZERO), 2: Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)}

class Kit532 extends J500.Shapes500:
	## a flat-sided shape with rounded corners. prof: [size (1 = R to the corner), height], bottom to top; first corner at +z
	func prism(m: String, sides: int, R: float, prof: Array, at := Vector3.ZERO, yaw := 0.0, rc := 0.12) -> void:
		if _rec and prof.size() > 1: _note(m, ["prism", m, sides, R, prof, at, yaw, rc]); return
		var pts := []      # [point, normal] round the outline
		for k in sides:
			for s in 5:
				var c := yaw + TAU * k / sides; var a := c + (s / 4.0 - 0.5) * TAU / sides
				var inner := R * (1.0 - rc)
				pts.append([Vector2(sin(c), cos(c)) * inner + Vector2(sin(a), cos(a)) * R * rc * cos(PI / sides), Vector2(sin(a), cos(a))])
		pts.append(pts[0])
		for i in prof.size() - 1:
			var ds: float = (prof[i + 1][0] - prof[i][0]) * R * cos(PI / sides); var dy: float = prof[i + 1][1] - prof[i][1]
			var sl := Vector2(dy, -ds).normalized()
			var vs := PackedVector3Array(); var ns := PackedVector3Array()
			for e in 2:
				for p in pts:
					var q: Vector2 = p[0] * float(prof[i + e][0]); var o: Vector2 = p[1]
					vs.append(at + Vector3(q.x, prof[i + e][1], q.y)); ns.append(Vector3(o.x * sl.x, sl.y, o.y * sl.x).normalized())
			_grid(m, vs, ns, pts.size())

	## a rounded box standing anywhere
	func boxt(m: String, xf: Transform3D, size: Vector3, r: float) -> void:
		if _rec: _note(m, ["boxt", m, xf, size, r]); return
		var t := J500.Shapes500.new(); t.box(m, Vector3.ZERO, size, r)
		add(t, xf)

	## another set of shapes, moved
	func add(t: J500.Shapes500, xf: Transform3D) -> void:
		if _rec and t._rec:      # o739: t's calls, moved
			for m in t._names: _names[m] = true
			_said.append(var_to_bytes(["add", t._said, xf])); return
		if _rec: _play()
		for m in t.p:
			if not p.has(m): p[m] = PackedVector3Array(); n[m] = PackedVector3Array(); ix[m] = PackedInt32Array()
			var b: int = p[m].size()
			for v in t.p[m]: p[m].append(xf * v)
			for v in t.n[m]: n[m].append((xf.basis * v).normalized())
			for i in t.ix[m]: ix[m].append(b + i)

	func _run(c: Array) -> void:      # o739
		match c[0]:
			"prism": prism(c[1], c[2], c[3], c[4], c[5], c[6], c[7])
			"boxt": boxt(c[1], c[2], c[3], c[4])
			"add":
				var t := Kit532.new(); t._rec = true; t._said = c[1]; t._play(); add(t, c[2])
			_: super(c)

static func _put(to: Node3D, ms: Dictionary, mats: Dictionary, at := Transform3D.IDENTITY) -> void:
	for k in ms:
		var mi := MeshInstance3D.new(); mi.name = "P532_" + k; mi.mesh = preload("res://scripts/level/o834/o834.gd").far(ms[k]); mi.material_override = mats[k]; mi.transform = at
		to.add_child(mi)

static func _hide(n: Node, keep: Array = []) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and not (c in keep): c.visible = false

# ------------------------------------------------------------------ lamp post
static func lamp(holder: Node3D, frame: Material, brass: Material, glow: MeshInstance3D) -> void:
	if not ON: return
	if not _cache.has("lamp"):
		var s := Kit532.new()
		s.prism("frame", 8, 0.31, [[0, 0.0], [1, 0.0], [1, 0.07], [0.93, 0.1], [0.8, 0.12], [0.76, 0.26], [0.8, 0.29], [0.74, 0.32], [0.0, 0.33]])
		s.turn("frame", [[0.15, 0.3], [0.13, 0.36], [0.1, 0.48], [0.085, 0.62], [0.07, 3.55], [0.07, 4.0]], Transform3D.IDENTITY, 20)
		for i in 8:      # raised ribs up the lower post
			var a := TAU * i / 8
			s.tube("frame", [Vector3(sin(a) * 0.092, 0.55, cos(a) * 0.092), Vector3(sin(a) * 0.084, 1.2, cos(a) * 0.084), Vector3(sin(a) * 0.076, 1.9, cos(a) * 0.076)], 0.011, 6)
		for y in [0.55, 1.95, 3.3]:
			s.turn("brass", [[0.07, y - 0.035], [0.105, y - 0.025], [0.118, y], [0.105, y + 0.025], [0.07, y + 0.035]], Transform3D.IDENTITY, 20)
		s.turn("brass", [[0.07, 3.98], [0.115, 4.0], [0.12, 4.04], [0.07, 4.08], [0.045, 4.12], [0.075, 4.17], [0.08, 4.21], [0.055, 4.26], [0.0, 4.29]], Transform3D.IDENTITY, 20)
		s.tube("brass", [Vector3(0.04, 3.8, 0), Vector3(0.35, 4.12, 0), Vector3(0.8, 4.28, 0), Vector3(1.22, 4.2, 0), Vector3(1.43, 4.02, 0), Vector3(1.45, 3.9, 0)], 0.036, 10)
		s.tube("brass", [Vector3(0.06, 3.35, 0), Vector3(0.24, 3.44, 0), Vector3(0.39, 3.62, 0), Vector3(0.4, 3.83, 0), Vector3(0.27, 3.93, 0), Vector3(0.14, 3.84, 0), Vector3(0.15, 3.7, 0), Vector3(0.25, 3.68, 0), Vector3(0.28, 3.76, 0)], 0.022, 8)
		s.turn("brass", [[0.0, 3.71], [0.034, 3.735], [0.034, 3.765], [0.0, 3.79]], Transform3D(Basis.IDENTITY, Vector3(0.27, 0.0, 0)), 12)
		var c := Vector3(1.45, 0, 0)
		# the lantern (a mesh of its own, so the camera's see-through rule for the post leaves it alone): a six-sided roof with a lip, corner bars, a floor with a drop
		s.prism("lantern", 6, 0.24, [[0, 3.665], [0.98, 3.665], [1.0, 3.68], [0.98, 3.7], [0.66, 3.75], [0.42, 3.81], [0.26, 3.86], [0.0, 3.87]], c)
		s.prism("lantern", 6, 0.2, [[0, 3.16], [0.62, 3.17], [0.95, 3.215], [1.0, 3.225], [1.0, 3.25], [0.93, 3.262], [0, 3.262]], c)
		s.turn("brass", [[0.0, 3.08], [0.022, 3.095], [0.028, 3.12], [0.014, 3.145], [0.04, 3.17]], Transform3D(Basis.IDENTITY, c), 12)
		s.turn("brass", [[0.045, 3.85], [0.05, 3.875], [0.028, 3.9], [0.028, 3.95]], Transform3D(Basis.IDENTITY, c), 12)
		for i in 6:
			var a := TAU * i / 6; var o := Vector3(sin(a), 0, cos(a)) * 0.178
			s.boxt("lantern", Transform3D(Basis(Vector3.UP, a), c + o + Vector3(0, 3.46, 0)), Vector3(0.026, 0.43, 0.026), 0.007)
			var b := a + PI / 6; var o2 := Vector3(sin(b), 0, cos(b)) * 0.156      # a glazing bar across each pane
			s.boxt("lantern", Transform3D(Basis(Vector3.UP, b), c + o2 + Vector3(0, 3.55, 0)), Vector3(0.17, 0.014, 0.014), 0.005)
		_cache.lamp = s.meshes()
		var g := Kit532.new()
		g.prism("g", 6, 0.17, [[0, -0.2], [1, -0.2], [1, 0.21], [0, 0.21]], Vector3.ZERO, 0.0, 0.06)
		_cache.glow = g.meshes().g
	_hide(holder, [glow]); glow.mesh = _cache.glow
	_put(holder, _cache.lamp, {frame = frame, lantern = frame, brass = brass})

# ------------------------------------------------------------------ hive
## tiers: the comb drums (they keep their nodes and shader); slots: the glowing doors, moved onto the nearest flat side
static func hive(holder: Node3D, tiers: Array, slots: Array, r: float, h: float, brass: Material, roof: Material) -> void:
	if not ON: return
	_hide(holder, tiers + slots)
	var s := Kit532.new(); var th := h / tiers.size()
	for i in tiers.size():
		var t: MeshInstance3D = tiers[i]; var cm: CylinderMesh = t.mesh; var R := cm.top_radius; var hh := cm.height / 2.0
		var k := Kit532.new(); var e := 0.035 / R
		k.prism("c", 6, R, [[0, -hh], [1.0 - e, -hh], [1.0 - e * 0.3, -hh + 0.012], [1, -hh + 0.035], [1, hh - 0.035], [1.0 - e * 0.3, hh - 0.012], [1.0 - e, hh], [0, hh]], Vector3.ZERO, 0.0, 0.09)
		t.mesh = k.meshes().c
		var y := th * i; var yaw := t.rotation.y
		s.prism("brass", 6, R + 0.05, [[0.9, y - 0.03], [0.985, y - 0.03], [1.0, y - 0.015], [1.0, y + 0.065], [0.985, y + 0.08], [0.9, y + 0.08]], Vector3.ZERO, yaw, 0.09)
		for j in 6:      # a rivet each side of every corner
			for sd in [-1, 1]:
				var c := yaw + TAU * j / 6 + PI / 6; var ap := (R + 0.05) * cos(PI / 6)
				var o: Vector3 = Vector3(sin(c), 0, cos(c)) * ap + Vector3(cos(c), 0, -sin(c)) * sd * R * 0.36 + Vector3(0, y + 0.025, 0)
				var bs := Basis(Vector3.UP, c) * Basis(Vector3.RIGHT, PI / 2)
				s.turn("brass", [[0.024, -0.004], [0.02, 0.01], [0.0, 0.016]], Transform3D(bs, o), 10)
	for n: MeshInstance3D in slots:
		var y: float = n.position.y; var i := clampi(int(y / th), 0, tiers.size() - 1)
		var t: MeshInstance3D = tiers[i]; var yaw := t.rotation.y + PI / 6
		var a: float = yaw + roundf((atan2(n.position.x, n.position.z) - yaw) / (PI / 3)) * PI / 3
		var ap: float = r * (1.0 if i % 2 == 0 else 0.94) * cos(PI / 6)
		var bs := Basis(Vector3.UP, a); var o: Vector3 = bs * Vector3(0, 0, ap) + Vector3(0, y, 0)
		n.scale = Vector3.ONE; n.basis = bs; n.position = o
		if not _cache.has("slot"):
			var g := Kit532.new(); g.box("g", Vector3.ZERO, Vector3(0.36, 0.1, 0.06), 0.028, 3); _cache.slot = g.meshes().g
		n.mesh = _cache.slot
		# a frame round the door and a sill to land on
		for sd in [-1, 1]:
			s.boxt("brass", Transform3D(bs, o + bs * Vector3(sd * 0.2, 0, 0.012)), Vector3(0.036, 0.17, 0.06), 0.012)
			s.boxt("brass", Transform3D(bs, o + bs * Vector3(0, sd * 0.068, 0.012)), Vector3(0.4, 0.034, 0.06), 0.012)
		s.boxt("roof", Transform3D(bs * Basis(Vector3.RIGHT, 0.12), o + bs * Vector3(0, -0.095, 0.075)), Vector3(0.44, 0.03, 0.17), 0.012)
	# the roof: three overlapping courses, then a knob
	var ry := PI / 6
	s.prism("roof", 6, r * 1.08, [[0, h - 0.02], [0.97, h - 0.02], [1.0, h], [1.0, h + 0.03], [0.98, h + 0.05], [0.66, h + 0.16], [0.7, h + 0.16], [0.7, h + 0.185],
		[0.68, h + 0.2], [0.37, h + 0.305], [0.41, h + 0.305], [0.41, h + 0.325], [0.39, h + 0.34], [0.08, h + 0.43], [0, h + 0.43]], Vector3.ZERO, ry, 0.07)
	s.turn("brass", [[0.1, h + 0.4], [0.09, h + 0.43], [0.045, h + 0.45], [0.05, h + 0.47], [0.085, h + 0.5], [0.08, h + 0.55], [0.04, h + 0.585], [0, h + 0.59]], Transform3D.IDENTITY, 16)
	_put(holder, s.meshes(), {brass = brass, roof = roof})

# ------------------------------------------------------------------ flower bed
## three boards a side, posts in the corners with turned-down brass caps. true = built, garden_kit skips its slabs
static func bed(holder: Node3D, w: float, d: float, h: float, plank: Material, brass: Material, soil: Material) -> bool:
	if not ON: return false
	var s := Kit532.new(); var t := 0.14; var n := maxi(2, roundi(h / 0.2)); var bh := h / n
	for i in n:
		var y := bh * (i + 0.5); var g := 0.012; var o := 0.006 * (i % 2)      # boards a hair in and out of line
		for sd in [-1, 1]:
			_boards(s, Vector3(0, y, sd * (d / 2 - t / 2 - o)), Vector3(w - 0.12, bh - g, t - 0.03), 0, i)
			_boards(s, Vector3(sd * (w / 2 - t / 2 - o), y, 0), Vector3(t - 0.03, bh - g, d - 0.12), 2, i + 1)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var c := Vector3(sx * (w / 2 - 0.075), 0, sz * (d / 2 - 0.075))
			s.box("plank", c + Vector3(0, (h + 0.01) / 2, 0), Vector3(0.17, h + 0.01, 0.17), 0.014)
			s.prism("brass", 4, 0.2 / sqrt(2.0), [[0.94, h - 0.035], [1.0, h - 0.03], [1.0, h + 0.04], [0.95, h + 0.052], [0.45, h + 0.075], [0.0, h + 0.08]], c, PI / 4, 0.1)
	s.box("back", Vector3(0, (h - 0.05) / 2, 0), Vector3(w - 0.12, h - 0.05, d - 0.12), 0.01)      # earth behind the gaps
	var ms := s.meshes()
	for k in [["x", 0], ["z", 2]]:
		_put(holder, {k[0]: ms[k[0]]}, {k[0]: plank}, LIE[k[1]]); ms.erase(k[0])
	_put(holder, ms, {plank = plank, brass = brass, back = soil})
	return true

## one course, cut into lengths of at most 2.4 m with the joints staggered
static func _boards(s: Kit532, at: Vector3, size: Vector3, ax: int, i: int) -> void:
	var len: float = size[ax]; var a := -len / 2; var step := 2.4
	var first := step if i % 2 == 0 else step * 0.5
	while a < len / 2 - 0.01:
		var b := minf(a + first, len / 2); first = step
		if len / 2 - b < 0.4: b = len / 2
		var z := size; z[ax] = b - a - 0.006; var p := at; p[ax] += (a + b) / 2
		s.boxt("x" if ax == 0 else "z", LIE[ax].inverse() * Transform3D(Basis.IDENTITY, p), z, 0.012); a = b

# ------------------------------------------------------------------ pot, paving stone (drawn many times, stretched to size)
static func pot() -> Mesh:
	if not _cache.has("pot"):
		var s := Kit532.new()
		s.turn("p", [[0.0, -0.5], [0.66, -0.5], [0.7, -0.47], [0.88, 0.2], [0.9, 0.22], [1.0, 0.23], [1.03, 0.26], [1.04, 0.45], [1.0, 0.5], [0.92, 0.5], [0.88, 0.46], [0.86, 0.3], [0.0, 0.32]], Transform3D.IDENTITY, 28)
		_cache.pot = s.meshes().p
	return _cache.pot

static func pave() -> Mesh:
	if not _cache.has("pave"):
		var vs := []; var rr := [1.0, 0.93, 1.04, 0.9, 1.0, 0.95, 1.02]      # a worn seven-sided stone
		var out := []
		for k in 7:
			var a := TAU * k / 7; var c := Vector2(cos(a), sin(a)) * float(rr[k])
			var p := Vector2(cos(a - TAU / 7), sin(a - TAU / 7)) * float(rr[(k + 6) % 7]); var q := Vector2(cos(a + TAU / 7), sin(a + TAU / 7)) * float(rr[(k + 1) % 7])
			for t in [0.0, 0.25, 0.5, 0.75, 1.0]:      # each corner worn round
				var u := c.lerp(p, 0.2).lerp(c, t); var v := c.lerp(c.lerp(q, 0.2), t); out.append(u.lerp(v, t))
		out.append(out[0])
		var s := Kit532.new()
		for ring in [[1.0, -0.5, 1.0, 0.1, 0.0], [1.0, 0.1, 0.97, 0.36, 0.35], [0.97, 0.36, 0.9, 0.5, 0.8], [0.9, 0.5, 0.0, 0.5, 1.0]]:
			vs = PackedVector3Array(); var ns := PackedVector3Array()
			for e in 2:
				for p in out:
					var q: Vector2 = p * float(ring[e * 2]); var nn: Vector2 = (p as Vector2).normalized() * (1.0 - float(ring[4]))
					vs.append(Vector3(q.x, ring[e * 2 + 1], q.y)); ns.append(Vector3(nn.x, float(ring[4]) + 0.001, nn.y).normalized())
			s._grid("p", vs, ns, out.size())
		_cache.pave = s.meshes().p
	return _cache.pave

# ------------------------------------------------------------------ gardening gear
static func tools(n: Node3D, mats: Dictionary) -> void:
	if not ON: return
	_hide(n)
	for c in n.get_children(): _hide(c)
	var one := I1067.ON      # i1067: each a piece of its own, so it can answer Vesk
	if not _cache.has("tools"):
		var sets := []; var s := Kit532.new(); var I := Transform3D.IDENTITY
		# watering can: rolled foot and rim, a spout with a brass rose, two handles
		s.turn("green", [[0.0, 0.0], [0.2, 0.0], [0.212, 0.012], [0.2, 0.03], [0.195, 0.1], [0.202, 0.11], [0.195, 0.12], [0.183, 0.36], [0.192, 0.375], [0.185, 0.395], [0.17, 0.4], [0.165, 0.37], [0.0, 0.37]], I, 28)
		s.tube("green", [Vector3(0.17, 0.1, 0), Vector3(0.27, 0.2, 0), Vector3(0.36, 0.36, 0), Vector3(0.42, 0.44, 0)], 0.028, 12)
		s.turn("brass", [[0.024, -0.05], [0.028, -0.03], [0.06, 0.02], [0.066, 0.03], [0.06, 0.04], [0.0, 0.052]], Transform3D(Basis(Vector3.BACK, -0.75), Vector3(0.45, 0.475, 0)), 18)
		s.tube("green", [Vector3(0.13, 0.385, 0), Vector3(0.08, 0.5, 0), Vector3(-0.05, 0.54, 0), Vector3(-0.15, 0.47, 0), Vector3(-0.165, 0.385, 0)], 0.014, 10)
		s.tube("green", [Vector3(-0.18, 0.34, 0), Vector3(-0.3, 0.33, 0), Vector3(-0.32, 0.2, 0), Vector3(-0.19, 0.1, 0)], 0.014, 10)
		# rake: a turned handle, a bent head and curved tines
		var k := Kit532.new()
		k.turn("plank", [[0.0, 0.0], [0.022, 0.006], [0.027, 0.03], [0.024, 0.2], [0.022, 1.42], [0.0, 1.44]], I, 14)
		k.turn("frame", [[0.026, 1.36], [0.032, 1.37], [0.03, 1.46], [0.018, 1.5]], I, 14)
		k.box("frame", Vector3(0, 1.5, 0), Vector3(0.035, 0.04, 0.44), 0.012)
		for i in 7: k.tube("frame", [Vector3(0, 1.5, -0.195 + i * 0.065), Vector3(0.012, 1.57, -0.195 + i * 0.065), Vector3(0.05, 1.63, -0.195 + i * 0.065)], 0.008, 6)
		var kx := Transform3D(Basis(Vector3.BACK, 0.35), Vector3(-0.6, 0, 0.1))
		if one: sets.append(["garden_can", s.meshes(), I]); sets.append(["garden_rake", k.meshes(), kx])
		else: s.add(k, kx)
		# seed sacks: slumped, tied at the neck with a frill above the cord
		for i in 2:
			var sx := Transform3D(Basis(Vector3.UP, i * 0.6), Vector3(-0.95 + i * 0.05, 0.0, -0.3 + i * 0.5))
			if one: var c := Kit532.new(); _sack(c, I, i); sets.append(["garden_sack", c.meshes(), sx])
			else: _sack(s, sx, i)
		# wheelbarrow: a flared tray with a rolled lip, bent-tube frame and grips, a spoked wheel
		var b := Kit532.new()
		_tray(b)
		b.box("soil", Vector3(0, 0.625, 0), Vector3(0.58, 0.05, 0.84), 0.02)
		for sx in [-1.0, 1.0]:
			b.tube("frame", [Vector3(sx * 0.06, 0.2, 0.6), Vector3(sx * 0.17, 0.3, 0.38), Vector3(sx * 0.26, 0.36, 0.0), Vector3(sx * 0.3, 0.46, -0.5), Vector3(sx * 0.3, 0.56, -0.95)], 0.02, 10)
			b.tube("rubber", [Vector3(sx * 0.3, 0.55, -0.9), Vector3(sx * 0.3, 0.585, -1.08)], 0.028, 12)
			b.tube("frame", [Vector3(sx * 0.27, 0.38, -0.2), Vector3(sx * 0.29, 0.08, -0.31), Vector3(sx * 0.29, 0.02, -0.36), Vector3(sx * 0.29, 0.02, -0.46), Vector3(sx * 0.295, 0.42, -0.44)], 0.016, 8)
		var wx := Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.2, 0.6))
		b.turn("rubber", [[0.145, -0.035], [0.18, -0.04], [0.197, -0.022], [0.2, 0.0], [0.197, 0.022], [0.18, 0.04], [0.145, 0.035]], wx, 32)
		b.turn("frame", [[0.15, -0.03], [0.125, -0.03], [0.125, 0.03], [0.15, 0.03]], wx, 32)
		b.turn("frame", [[0.0, -0.07], [0.032, -0.065], [0.032, 0.065], [0.0, 0.07]], wx, 16)
		for i in 6:
			var a := TAU * i / 6
			b.tube("frame", [wx.origin + Vector3(0, cos(a), sin(a)) * 0.02, wx.origin + Vector3(0, cos(a), sin(a)) * 0.13], 0.008, 6)
		var bx := Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.6, 0, -0.9))
		if one: sets.append(["garden_barrow", b.meshes(), bx]); _cache.tools = sets
		else: s.add(b, bx); _cache.tools = s.meshes()
	if one: I1067.put(n, _cache.tools, mats)
	else: _put(n, _cache.tools, mats)

static func _sack(s: Kit532, xf: Transform3D, seed_: int) -> void:
	var prof := [[0.0, 0.0], [0.7, 0.0], [0.93, 0.03], [1.0, 0.1], [1.0, 0.2], [0.93, 0.32], [0.76, 0.42], [0.5, 0.48], [0.24, 0.51], [0.2, 0.53], [0.26, 0.56], [0.36, 0.6], [0.3, 0.605], [0.0, 0.57]]
	var seg := 32; var rows := []
	for r in prof.size():
		var row := PackedVector3Array(); var u := float(r) / (prof.size() - 1)
		for i in seg + 1:
			var a := TAU * i / seg; var up := smoothstep(0.35, 0.7, u)      # folds gather toward the neck
			var f := 1.0 + 0.09 * up * cos(a * 9.0) + 0.05 * (1.0 - up) * sin(a * 3.0 + seed_ * 2.0 + u * 5.0)
			row.append(Vector3(cos(a) * 0.29 * prof[r][0] * f + 0.03 * up * (1 - 2 * seed_), prof[r][1], sin(a) * 0.23 * prof[r][0] * f))
		rows.append(row)
	var vs := PackedVector3Array(); var ns := PackedVector3Array()
	for r in rows.size():
		for i in seg + 1:
			var du: Vector3 = rows[r][(i + 1) % seg] - rows[r][(i - 1 + seg) % seg]
			var dv: Vector3 = rows[mini(r + 1, rows.size() - 1)][i] - rows[maxi(r - 1, 0)][i]
			var nn := dv.cross(du); nn = Vector3.DOWN if r == 0 else Vector3.UP if r == rows.size() - 1 or nn.length() < 1e-7 else nn.normalized()
			vs.append(xf * rows[r][i]); ns.append(xf.basis * nn)
	s._grid("sack", vs, ns, seg + 1)
	s.turn("plank", [[0.058, 0.505], [0.068, 0.515], [0.068, 0.53], [0.058, 0.54]], xf * Transform3D(Basis.from_scale(Vector3(1.05, 1, 0.85)), Vector3(0.03 * (1 - 2 * seed_), 0, 0)), 20)

## the barrow's tray: a square bowl, wider at the lip, seen from both sides
static func _tray(b: Kit532) -> void:
	for f in [[1.0, 0.0], [0.955, 0.018]]:      # outside, then the inside a sheet's thickness in
		var k: float = f[0]; var up: float = f[1]
		var out := []
		for c in 4:
			for i in 6:
				var a := TAU * c / 4 + PI / 2 * i / 5.0
				out.append(Vector2(signf(cos(TAU * c / 4 + PI / 4)) * 0.24 + cos(a) * 0.12, signf(sin(TAU * c / 4 + PI / 4)) * 0.39 + sin(a) * 0.12))
		out.append(out[0])
		var prof := [[0.0, 0.33], [0.62, 0.33], [0.7, 0.35], [1.0, 0.68]]
		for r in 3:
			var vs := PackedVector3Array(); var ns := PackedVector3Array()
			for e in 2:
				for p in out:
					var q: Vector2 = p * float(prof[r + e][0]) * k; var o: Vector2 = (p as Vector2).normalized()
					var nn := (Vector3(o.x, -0.45, o.y) if r == 2 else Vector3.DOWN).normalized() * (1.0 if up == 0.0 else -1.0)
					vs.append(Vector3(q.x, prof[r + e][1] + up * (0.0 if r + e == 3 else 1.0), q.y)); ns.append(nn)
			b._grid("tub", vs, ns, out.size())
	var lip := []
	for i in 33:
		var a := TAU * i / 32; var c := cos(a); var z := sin(a)
		lip.append(Vector3(signf(c) * 0.355 * pow(absf(c), 0.35), 0.68, signf(z) * 0.505 * pow(absf(z), 0.35)))
	b.tube("tub", lip, 0.014, 8)
