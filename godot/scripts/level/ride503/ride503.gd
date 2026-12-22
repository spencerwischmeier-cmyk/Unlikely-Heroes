extends RefCounted
## ride503: the things Vesk swings from, bounces on and rides hold up close. PC only; `--no-ride503` = off.
##  HOOK   the swing-hook drone: rounded hull with a belly band and vents, a swivel that really holds the ring, grips on the
##         ring, ducts and hubs round its fans (it was a box with a ring floating under it)
##  PAD    the jump pad: a turned and bolted base, a bevelled cap with grip rings
##  DECK   the moving decks: a steel frame and beams under the slab, rubber corners, ribbed hover pods
##  KEEL   the floating ledges and sky pads: the bare six-sided cone under them is a finned hover keel
## Looks only: collision, sizes, landing tops, glow colours and everything that moves them are untouched. The pieces other
## scripts drive (the hook's ring, the pad's cap, the pods' lamps) stay the same nodes in the same order.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-ride503") and Device.tier() == "pc"
static var _kits := {}
static var _mats := {}

static func _mat(L, key: String) -> Material:
	match key:
		"dark": return L.mat_dark
		"brass": return L.mat_brass
	if not _mats.has(key):
		_mats[key] = M.std(Color(0.07, 0.075, 0.08), 0.0, 0.85) if key == "rubber" else M.std(Color(0.44, 0.47, 0.51), 0.65, 0.42)
	return _mats[key]

static func _kit(id: String, make: Callable) -> Dictionary:
	if not _kits.has(id):
		var s := J500.Shapes500.new(); make.call(s); _kits[id] = s.meshes()
	return _kits[id]

static func _put(L, id: String, to: Node, make: Callable, at := Vector3.ZERO, shadow := false) -> void:
	var k := _kit(id, make)
	for key in k:
		var mi := MeshInstance3D.new(); mi.name = "Ride503_" + key
		mi.mesh = k[key]; mi.material_override = _mat(L, key); mi.position = at
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 90.0
		to.add_child(mi)

static func _bolt(s, at: Vector3, face := Vector3.UP, r := 0.03) -> void:
	var b := Basis(Quaternion(Vector3.UP, face)) if face.dot(Vector3.UP) > -0.99 else Basis(Vector3.RIGHT, PI)
	s.turn("steel", [[r, -0.006], [r, r * 0.45], [r * 0.7, r * 0.75], [0.0, r * 0.75]], Transform3D(b, at), 6)

static func hook(L, n: Node3D, ring: MeshInstance3D, hull: MeshInstance3D) -> void:
	if not ON: return
	hull.mesh = _kit("hull", func(s): s.box("m", Vector3.ZERO, Vector3(1.2, 0.45, 1.2), 0.1, 3)).m
	_put(L, "hookbody", n, func(s):
		s.box("brass", Vector3(0, 0.79, 0), Vector3(1.215, 0.05, 1.215), 0.012, 1)
		s.box("steel", Vector3(0, 1.13, 0), Vector3(0.62, 0.05, 0.7), 0.02)      # service hatch
		for x in [-0.25, 0.25]:
			for z in [-0.29, 0.29]: _bolt(s, Vector3(x, 1.155, z), Vector3.UP, 0.022)
		for sz in [-1.0, 1.0]:
			for i in 4: s.box("rubber", Vector3(0, 0.87 + i * 0.045, sz * 0.6), Vector3(0.6, 0.018, 0.02), 0.006, 1)
			for sx in [-1.0, 1.0]: s.box("rubber", Vector3(sx * 0.565, 0.9, sz * 0.565), Vector3(0.1, 0.3, 0.1), 0.03)
		# the swivel: a collar under the hull, the axle that carries the ring and the lamp
		s.turn("steel", [[0.0, 0.5], [0.07, 0.5], [0.09, 0.53], [0.09, 0.6], [0.2, 0.64], [0.24, 0.69]], Transform3D.IDENTITY, 20)
		s.turn("dark", [[0.03, 0.18], [0.03, 0.55]], Transform3D.IDENTITY, 10)
		s.turn("steel", [[0.0, -0.24], [0.05, -0.235], [0.07, -0.2], [0.06, -0.17]], Transform3D.IDENTITY, 14)
		s.turn("steel", [[0.09, 0.17], [0.07, 0.21], [0.03, 0.235]], Transform3D.IDENTITY, 14)
		for sx in [-1.0, 1.0]:
			var xf := Transform3D(Basis.IDENTITY, Vector3(sx * 0.8, 1.2, 0))
			s.turn("dark", [[0.505, 0.06], [0.505, -0.07], [0.52, -0.085], [0.545, -0.06], [0.545, 0.05], [0.525, 0.07], [0.505, 0.06]], xf, 32)
			s.turn("steel", [[0.09, -0.07], [0.09, 0.04], [0.07, 0.07], [0.0, 0.08]], xf, 14)
			for i in 3:
				var a := TAU * i / 3.0 + (0.0 if sx < 0.0 else PI)
				s.tube("steel", [xf.origin + Vector3(cos(a) * 0.07, -0.05, sin(a) * 0.07), xf.origin + Vector3(cos(a) * 0.52, -0.05, sin(a) * 0.52)], 0.016, 6)
			for sz in [-0.22, 0.22]: s.tube("dark", [Vector3(sx * 0.42, 1.08, sz), Vector3(sx * 0.42, 1.15, sz * 1.4)], 0.03, 8))
	# (grips on the ring itself, so they turn with it)
	_put(L, "grips", ring, func(s):
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			var o := Vector3(cos(a), 0, sin(a)); var t := Vector3(-sin(a), 0, cos(a))
			s.turn("rubber", [[0.12, -0.075], [0.133, -0.065], [0.133, 0.065], [0.12, 0.075]], Transform3D(Basis(o, t, o.cross(t)), o * 0.54), 16))

static func pad(L, n: Node3D, base: MeshInstance3D, top: MeshInstance3D) -> void:
	if not ON: return
	base.mesh = _kit("padbase", func(s):      # (node sits at y 0.12)
		s.turn("m", [[1.25, -0.125], [1.25, -0.06], [1.22, -0.035], [1.15, -0.03], [1.11, 0.1], [1.085, 0.125], [0.99, 0.125], [0.975, 0.11], [0.975, 0.06], [0.0, 0.06]], Transform3D.IDENTITY, 48)).m
	top.mesh = _kit("padtop", func(s):
		s.turn("m", [[0.95, -0.05], [0.95, 0.02], [0.94, 0.04], [0.92, 0.05], [0.0, 0.05]], Transform3D.IDENTITY, 48)).m
	_put(L, "padbolts", n, func(s):
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			_bolt(s, Vector3(cos(a) * 1.185, 0.088, sin(a) * 1.185), Vector3.UP, 0.03)
			s.box("steel", Vector3(cos(a + 0.39) * 1.03, 0.243, sin(a + 0.39) * 1.03), Vector3(0.05, 0.02, 0.05), 0.008, 1))
	_put(L, "padgrip", top, func(s):      # thin rubber rings on the cap: it flexes, he grips
		for r in [0.34, 0.6, 0.84]:
			s.turn("rubber", [[r + 0.022, 0.049], [r + 0.018, 0.056], [r - 0.018, 0.056], [r - 0.022, 0.049]], Transform3D.IDENTITY, 48))

## a moving deck's fittings; `pods` = its two hover pods' housings
static func deck(L, body: Node3D, size: Vector3, pods: Array) -> void:
	if not ON: return
	for p in pods:
		(p as MeshInstance3D).mesh = _kit("pod", func(s):      # within the old cone: 0.35 at the top, 0.5 at the mouth, 0.6 high
			s.turn("m", [[0.33, -0.27], [0.42, -0.3], [0.5, -0.28], [0.5, -0.2], [0.46, -0.17], [0.44, -0.08], [0.46, -0.06], [0.455, 0.0], [0.425, 0.02], [0.41, 0.1],
				[0.425, 0.12], [0.42, 0.18], [0.39, 0.2], [0.36, 0.3]], Transform3D.IDENTITY, 28)).m
	_put(L, "deck%s" % size, body, func(s):
		var h := size * 0.5
		for sz in [-1.0, 1.0]: s.box("dark", Vector3(0, -h.y - 0.045, sz * (h.z - 0.16)), Vector3(size.x - 0.2, 0.1, 0.12), 0.02)
		for sx in [-1.0, 1.0]:
			s.box("dark", Vector3(sx * (h.x - 0.16), -h.y - 0.045, 0), Vector3(0.12, 0.1, size.z - 0.44), 0.02)
			s.box("dark", Vector3(sx * size.x * 0.3, -h.y - 0.04, 0), Vector3(0.2, 0.09, size.z - 0.44), 0.02)
			for sz in [-1.0, 1.0]:
				s.box("rubber", Vector3(sx * (h.x - 0.07), -0.04, sz * (h.z - 0.07)), Vector3(0.17, size.y - 0.1, 0.17), 0.04)
				_bolt(s, Vector3(sx * (h.x + 0.013), 0.05, sz * (h.z - 0.07)), Vector3(sx, 0, 0), 0.025)
				_bolt(s, Vector3(sx * (h.x - 0.07), 0.05, sz * (h.z + 0.013)), Vector3(0, 0, sz), 0.025))

## the keel under a floating ledge (r, height hh, its top at `top`): stands in for the bare cone, which stays, hidden,
## for the scripts that know a ledge by it
static func keel(L, cone: MeshInstance3D, top: Vector3, r: float, hh: float) -> void:
	if not ON: return
	cone.visible = false
	_put(L, "keel%.2f|%.2f" % [r, hh], L, func(s):
		s.turn("dark", [[0.0, -hh], [r * 0.16, -hh], [r * 0.24, -hh * 0.93], [r * 0.24, -hh * 0.8], [r * 0.34, -hh * 0.66], [r * 0.6, -hh * 0.36], [r * 0.8, -hh * 0.16], [r * 0.8, -hh * 0.1],
			[r, -hh * 0.07], [r, 0.0]], Transform3D.IDENTITY, 24)
		s.turn("steel", [[r * 0.25, -hh * 0.9], [r * 0.275, -hh * 0.89], [r * 0.275, -hh * 0.84], [r * 0.25, -hh * 0.83]], Transform3D.IDENTITY, 24)
		for i in 6:
			var a := TAU * i / 6.0; var o := Vector3(cos(a), 0, sin(a))
			s.tube("steel", [o * r * 0.86 + Vector3(0, -hh * 0.06, 0), o * r * 0.63 + Vector3(0, -hh * 0.38, 0), o * r * 0.28 + Vector3(0, -hh * 0.8, 0)], minf(0.035, r * 0.04), 6), top, true)
